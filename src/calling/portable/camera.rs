// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! Feed OST's video sender from local DirectShow/GDI or AVFoundation inputs.
//! The subprocess only reads a device and writes raw I420 frames to a pipe.
use anyhow::{Context, Result, ensure};
use std::{
    io::Read,
    path::PathBuf,
    process::{Child, Command, Stdio},
    sync::{
        Mutex, PoisonError,
        atomic::{AtomicBool, Ordering},
        mpsc,
    },
    thread,
    time::{Duration, Instant},
};

pub const AVATAR_DEVICE: &str = "ost-avatar";
pub(crate) const STOP_WAIT: Duration = Duration::from_secs(1);
pub(crate) fn finish_thread(t: thread::JoinHandle<()>, limit: Duration) {
    if thread::current().id() == t.thread().id() {
        return;
    }
    let start = Instant::now();
    while !t.is_finished() && start.elapsed() < limit {
        thread::sleep(Duration::from_millis(5));
    }
    if t.is_finished() {
        let _ = t.join();
    }
}

pub struct YuvFrame {
    pub width: u32,
    pub height: u32,
    pub data: Vec<u8>,
}
pub struct CameraCapture {
    child: Option<Child>,
    handle: Option<thread::JoinHandle<()>>,
    stop: std::sync::Arc<AtomicBool>,
}
impl Drop for CameraCapture {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Release);
        if let Some(mut child) = self.child.take() {
            let _ = child.kill();
            let _ = child.wait();
        }
        if let Some(handle) = self.handle.take() {
            finish_thread(handle, STOP_WAIT);
        }
    }
}

fn ffmpeg() -> Result<Command> {
    let name = if cfg!(windows) {
        "ffmpeg.exe"
    } else {
        "ffmpeg"
    };
    let path = std::env::var_os("OST_FFMPEG")
        .map(PathBuf::from)
        .or_else(|| {
            let bundled = std::env::current_exe().ok()?.with_file_name(name);
            bundled.is_file().then_some(bundled)
        })
        .or_else(|| {
            std::env::split_paths(&std::env::var_os("PATH").unwrap_or_default())
                .chain([
                    PathBuf::from("/opt/homebrew/bin"),
                    PathBuf::from("/usr/local/bin"),
                ])
                .filter(|dir| dir.is_absolute())
                .map(|dir| dir.join(name))
                .find(|p| p.is_file())
        })
        .filter(|p| p.is_absolute() && p.is_file())
        .context("Install FFmpeg for capture")?;
    let mut cmd = Command::new(path);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(0x08000000);
    }
    cmd.env_remove("FFREPORT")
        .stdin(Stdio::null())
        .args(["-nostdin", "-hide_banner"]);
    Ok(cmd)
}

/// A camera OST can use.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CameraInfo {
    /// What Settings keeps: `pipewire:<node.name>` or `/dev/videoN`.
    pub id: String,
    pub name: String,
    /// The V4L2 node behind it, when there is one (its controls).
    pub v4l2_path: Option<String>,
}

pub const IN_USE_FAILURES: u32 = 5;
pub fn in_use_by_another_app(_: &anyhow::Error) -> bool {
    false
}
pub fn prepare() {}
pub fn camera_count_quietly() -> Option<usize> {
    None
}
/// The camera list for the UI thread, which asks every second or two while
/// Settings shows it. Listing runs FFmpeg (some 100 ms), so only the first
/// call waits: later ones get the last list and refresh it behind them.
pub fn cameras_shown() -> Vec<CameraInfo> {
    let last = kept().clone();
    let Some((at, names)) = last else {
        return cameras();
    };
    if at.elapsed() > KEPT_FOR && !REFRESHING.swap(true, Ordering::AcqRel) {
        let spawned = thread::Builder::new()
            .name("ost-camera-list".into())
            .spawn(|| {
                fresh_names();
                REFRESHING.store(false, Ordering::Release);
            });
        if spawned.is_err() {
            REFRESHING.store(false, Ordering::Release);
        }
    }
    allowed(names)
}
/// The list, read again only when one of `ids` isn't in the last one.
pub fn cameras_with(ids: &[&str]) -> Vec<CameraInfo> {
    let names = kept().clone().map(|(_, names)| names).unwrap_or_default();
    let list = allowed(names);
    if !ids.is_empty() && ids.iter().all(|id| find(&list, id).is_some()) {
        return list;
    }
    cameras()
}

const KEPT_FOR: Duration = Duration::from_millis(900);
/// The camera names FFmpeg last listed, and when.
static KEPT: Mutex<Option<(Instant, Vec<String>)>> = Mutex::new(None);
static REFRESHING: AtomicBool = AtomicBool::new(false);

fn kept() -> std::sync::MutexGuard<'static, Option<(Instant, Vec<String>)>> {
    KEPT.lock().unwrap_or_else(PoisonError::into_inner)
}
fn fresh_names() -> Vec<String> {
    let names = inputs(false).unwrap_or_default();
    *kept() = Some((Instant::now(), names.clone()));
    names
}
pub fn first_camera() -> Option<CameraInfo> {
    cameras().into_iter().next()
}
pub fn find<'a>(list: &'a [CameraInfo], id: &str) -> Option<&'a CameraInfo> {
    list.iter().find(|c| c.id == id)
}
pub fn same_camera(a: &str, b: &str) -> bool {
    a == b
}
pub fn is_camera_id(id: &str) -> bool {
    id == AVATAR_DEVICE || id.starts_with("native:")
}
pub fn list_devices() -> Vec<(String, String)> {
    cameras().into_iter().map(|c| (c.id, c.name)).collect()
}

#[path = "camera/devices.rs"]
mod devices;
use devices::video_names;

fn inputs(screen: bool) -> Result<Vec<String>> {
    let mut cmd = ffmpeg()?;
    #[cfg(windows)]
    cmd.args(["-list_devices", "true", "-f", "dshow", "-i", "dummy"]);
    #[cfg(target_os = "macos")]
    cmd.args(["-f", "avfoundation", "-list_devices", "true", "-i", ""]);
    Ok(video_names(
        &String::from_utf8_lossy(&cmd.output()?.stderr),
        cfg!(target_os = "macos"),
        screen,
    ))
}

pub fn cameras() -> Vec<CameraInfo> {
    allowed(fresh_names())
}

/// The cameras of `names` the organization's policy allows (asked each
/// time, never kept).
fn allowed(names: Vec<String>) -> Vec<CameraInfo> {
    let policy = crate::policy::current();
    names
        .into_iter()
        .filter(|name| policy.camera_allowed(name))
        .map(|name| CameraInfo {
            id: format!("native:{name}"),
            name,
            v4l2_path: None,
        })
        .collect()
}

impl CameraCapture {
    pub fn start(
        device: Option<&str>,
        width: u32,
        height: u32,
        fps: u32,
    ) -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        Self::start_cancellable(device, width, height, fps, None)
    }
    pub fn start_cancellable(
        device: Option<&str>,
        width: u32,
        height: u32,
        fps: u32,
        cancel: Option<&AtomicBool>,
    ) -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        if device == Some(AVATAR_DEVICE) {
            return Ok(Self::avatar(width, height, fps));
        }
        let mut cmd = ffmpeg()?;
        let camera = cameras()
            .into_iter()
            .find(|c| device.is_none_or(|id| c.id == id))
            .context("Camera unavailable")?;
        ensure!(
            !cancel.is_some_and(|flag| flag.load(Ordering::Relaxed)),
            "Cancelled"
        );
        #[cfg(windows)]
        cmd.args(["-f", "dshow", "-i", &format!("video={}", camera.name)]);
        #[cfg(target_os = "macos")]
        cmd.args([
            "-f",
            "avfoundation",
            "-framerate",
            "30",
            "-i",
            &format!("{}:none", camera.name),
        ]);
        Self::pipe(cmd, width, height, fps)
    }

    #[cfg(feature = "screencast")]
    pub(super) fn screen() -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        let mut cmd = ffmpeg()?;
        #[cfg(windows)]
        cmd.args(["-f", "gdigrab", "-framerate", "10", "-i", "desktop"]);
        #[cfg(target_os = "macos")]
        {
            let name = inputs(true)?
                .into_iter()
                .next()
                .context("No screen capture input")?;
            cmd.args([
                "-f",
                "avfoundation",
                "-framerate",
                "10",
                "-i",
                &format!("{name}:none"),
            ]);
        }
        Self::pipe(cmd, 1280, 720, 10)
    }
    fn pipe(
        mut cmd: Command,
        width: u32,
        height: u32,
        fps: u32,
    ) -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        ensure!(
            width > 0
                && height > 0
                && width <= 4096
                && height <= 4096
                && width.is_multiple_of(2)
                && height.is_multiple_of(2)
        );
        let filter = format!(
            "fps={fps},scale={width}:{height}:force_original_aspect_ratio=decrease:force_divisible_by=2,pad={width}:{height}:(ow-iw)/2:(oh-ih)/2"
        );
        let mut capture = Self {
            child: Some(
                cmd.args([
                    "-an", "-vf", &filter, "-pix_fmt", "yuv420p", "-f", "rawvideo", "pipe:1",
                ])
                .stdout(Stdio::piped())
                .stderr(Stdio::null())
                .spawn()?,
            ),
            handle: None,
            stop: Default::default(),
        };
        let mut reader = capture
            .child
            .as_mut()
            .and_then(|c| c.stdout.take())
            .context("Missing video stream")?;
        let (tx, rx) = mpsc::sync_channel(2);
        let stop = capture.stop.clone();
        capture.handle = Some(
            thread::Builder::new()
                .name("ost-video-input".into())
                .spawn(move || {
                    while !stop.load(Ordering::Acquire) {
                        let mut data = vec![0; (width * height * 3 / 2) as usize];
                        if reader.read_exact(&mut data).is_err()
                            || matches!(
                                tx.try_send(YuvFrame {
                                    width,
                                    height,
                                    data
                                }),
                                Err(mpsc::TrySendError::Disconnected(_))
                            )
                        {
                            break;
                        }
                    }
                    stop.store(true, Ordering::Release);
                })?,
        );
        Ok((capture, rx))
    }
    pub(super) fn ended(&self) -> bool {
        self.stop.load(Ordering::Acquire)
    }
}
use std::sync::Arc;
impl CameraCapture {
    fn avatar(width: u32, height: u32, fps: u32) -> (Self, mpsc::Receiver<YuvFrame>) {
        let (tx, rx) = mpsc::sync_channel::<YuvFrame>(2);
        let stop = Arc::new(AtomicBool::new(false));
        let stop2 = stop.clone();
        let every = Duration::from_millis(1000 / u64::from(fps.max(1)));
        let handle = std::thread::spawn(move || {
            tracing::info!("Avatar camera: {width}x{height} at {fps} fps");
            let mut next = Instant::now();
            loop {
                if let Some(f) = ost_vfx::avatar::tick(width, height) {
                    let mut data = vec![0u8; (width * height * 3 / 2) as usize];
                    ost_vfx::filter::nv12_to_i420(
                        &f.data,
                        width as usize,
                        height as usize,
                        &mut data,
                    );
                    match tx.try_send(YuvFrame {
                        width,
                        height,
                        data,
                    }) {
                        Ok(()) | Err(mpsc::TrySendError::Full(_)) => {}
                        Err(mpsc::TrySendError::Disconnected(_)) => break,
                    }
                }
                if stop2.load(Ordering::Relaxed) {
                    break;
                }
                next += every;
                let now = Instant::now();
                if next > now {
                    std::thread::sleep(next - now);
                } else {
                    next = now;
                }
            }
            tracing::info!("Avatar camera stopped");
        });
        (
            CameraCapture {
                handle: Some(handle),
                stop,
                child: None,
            },
            rx,
        )
    }
}

#[cfg(feature = "video-capture")]
pub fn cam_test() -> anyhow::Result<()> {
    let (_camera, rx) = CameraCapture::start(None, 640, 480, 15)?;
    let frame = rx.recv_timeout(Duration::from_secs(10))?;
    println!("Captured {}x{} frame", frame.width, frame.height);
    Ok(())
}
