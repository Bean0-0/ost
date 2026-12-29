// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

#![cfg(all(not(target_os = "linux"), feature = "audio", feature = "screencast"))]
use teams_cli::calling::{
    apm::{CHUNK, NoiseLevel, Processor},
    remote_input,
    screencast::{ScreenCapture, Source},
};

#[test]
fn processes_native_call_frames() {
    let mut apm = Processor::new().expect("48 kHz audio processor");
    apm.configure(true, NoiseLevel::Low, true);
    for _ in 0..40 {
        apm.render(&mut [32; CHUNK]);
        let mut mic = [200; CHUNK];
        apm.capture(&mut mic, 20);
    }
}

#[tokio::test]
async fn window_and_unspecified_shares_never_capture_the_desktop() {
    assert!(ScreenCapture::start().await.is_err());
    assert!(ScreenCapture::start_kind(Source::Window).await.is_err());
    assert!(ScreenCapture::start_kind(Source::Any).await.is_err());
    assert!(!remote_input::available().await);
}

/// Settings asks for the camera list on the UI thread every second or two:
/// only the first call may wait for FFmpeg. (Lists names, opens no camera.)
#[cfg(feature = "video")]
#[test]
fn a_shown_camera_list_never_waits_again() {
    use std::time::{Duration, Instant};
    use teams_cli::calling::camera::cameras_shown;
    let first = cameras_shown();
    std::thread::sleep(Duration::from_secs(1));
    let start = Instant::now();
    let again = cameras_shown();
    let took = start.elapsed();
    assert_eq!(first, again);
    assert!(took < Duration::from_millis(50), "waited {took:?}");
}
