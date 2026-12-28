// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! No desktop loopback backend is installed on this platform.
pub struct SystemSound;
impl SystemSound {
    pub fn start() -> anyhow::Result<Self> {
        anyhow::bail!("System audio sharing is unavailable on this platform")
    }
}
pub fn running() -> bool {
    false
}
pub fn mix(mic: Option<Vec<i16>>, _: usize) -> Option<Vec<i16>> {
    mic
}
