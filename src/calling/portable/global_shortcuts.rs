// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! Only in-app shortcuts are available without a desktop portal.
#[derive(serde::Serialize)]
pub struct CallKeysStatus {
    state: &'static str,
}
impl CallKeysStatus {
    pub fn bound(&self) -> Vec<&str> {
        Vec::new()
    }
}
pub async fn register_host_app() {}
pub async fn run(
    _: tokio::sync::mpsc::UnboundedReceiver<()>,
    show: impl Fn(&CallKeysStatus) + Send + Sync,
    _: impl Fn(String) + Send + Sync,
) {
    show(&CallKeysStatus { state: "none" });
}
