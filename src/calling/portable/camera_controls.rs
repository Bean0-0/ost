// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! V4L2 controls are never offered for a native camera.
use anyhow::{Result, bail};
pub fn controls(_: &str) -> Result<Vec<serde_json::Value>> {
    Ok(Vec::new())
}
pub fn auto_state(_: &str) -> Result<Option<bool>> {
    Ok(None)
}
pub fn set_preferred_auto(_: Option<bool>) {}
pub fn set_auto(_: &str, _: bool) -> Result<usize> {
    bail!("No V4L2 controls")
}
pub fn set(_: &str, _: u32, _: i64) -> Result<()> {
    bail!("No V4L2 controls")
}
pub fn reset(_: &str) -> Result<()> {
    bail!("No V4L2 controls")
}
