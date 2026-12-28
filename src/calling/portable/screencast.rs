// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

use super::camera::{CameraCapture, YuvFrame};
use super::content_camera::ContentCamera;
use anyhow::Result;
use std::sync::{
    Arc,
    atomic::{AtomicBool, Ordering},
    mpsc,
};
/// What the desktop's picker offers.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Source {
    Any,
    Screen,
    Window,
}

pub struct ScreenCapture {
    camera: Option<CameraCapture>,
    _content: Option<ContentCamera>,
    stop: Arc<AtomicBool>,
}
impl ScreenCapture {
    pub async fn start() -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        Self::start_kind(Source::Screen).await
    }
    pub async fn start_kind(kind: Source) -> Result<(Self, mpsc::Receiver<YuvFrame>)> {
        anyhow::ensure!(
            kind == Source::Screen,
            "Choose Screen explicitly. Window sharing is unavailable on this platform."
        );
        let (camera, frames) = tokio::task::spawn_blocking(CameraCapture::screen).await??;
        Ok((
            Self {
                camera: Some(camera),
                _content: None,
                stop: Default::default(),
            },
            frames,
        ))
    }
    pub fn from_content_camera(camera: &ContentCamera) -> (Self, mpsc::Receiver<YuvFrame>) {
        let (frames, stop) = camera.share();
        (
            Self {
                camera: None,
                _content: Some(camera.clone()),
                stop,
            },
            frames,
        )
    }
    pub fn ended(&self) -> bool {
        self.stop.load(Ordering::Acquire) || self.camera.as_ref().is_some_and(CameraCapture::ended)
    }
}
impl Drop for ScreenCapture {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Release);
    }
}
pub fn shared_window() -> Option<super::shared_window::SharedWindow> {
    None
}
pub fn shared_source() -> Option<&'static str> {
    None
}
pub fn last_size() -> Option<(u32, u32)> {
    None
}
pub fn shared_geometry() -> Option<StreamGeometry> {
    None
}
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StreamGeometry {
    pub position: Option<(i32, i32)>,
    pub size: Option<(i32, i32)>,
}
