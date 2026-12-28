// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! Do not accept remote control without a permission-granting backend.
pub async fn available() -> bool {
    false
}
pub struct Injector;
impl Injector {
    pub async fn start(_: super::screencast::Source) -> anyhow::Result<Self> {
        anyhow::bail!("Remote control unavailable")
    }
    pub async fn inject(&mut self, _: &[u8]) -> anyhow::Result<()> {
        anyhow::bail!("Remote control unavailable")
    }
    pub async fn stop(self) {}
}
