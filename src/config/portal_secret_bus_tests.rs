// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! The app's secret from a stand-in Secret portal: the device fixtures' mock
//! portal (tools/coverage/mock_portal.py) on a private session bus. Ignored
//! unless built for the Coverage workflow (`--cfg ost_coverage`, which
//! installs dbus-daemon and Python's D-Bus and GLib bindings); elsewhere, run
//! with `--include-ignored`.

use super::*;
use crate::calling::global_shortcuts::APP_ID;
use ashpd::zbus;
use std::process::{Child, Command};

/// A session bus of its own: no service directories, so the machine's own
/// portal is never started on it.
const BUS_CONFIG: &str = r#"<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:tmpdir=/tmp</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
"#;

/// That bus with the mock portal on it; both stop when it's dropped.
struct Bus {
    dir: PathBuf,
    children: Vec<Child>,
    address: String,
}

impl Bus {
    async fn start() -> Bus {
        let dir = std::env::temp_dir().join(format!("ost-secret-bus-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).expect("a scratch directory");
        let config = dir.join("bus.conf");
        std::fs::write(&config, BUS_CONFIG).unwrap();
        let address = format!("unix:path={}", dir.join("bus").display());
        let daemon = Command::new("dbus-daemon")
            .arg(format!("--config-file={}", config.display()))
            .arg(format!("--address={address}"))
            .args(["--nofork", "--nopidfile"])
            .spawn()
            .expect("dbus-daemon (the Coverage job installs it)");
        let mut bus = Bus {
            dir,
            children: vec![daemon],
            address,
        };
        let c = bus.connect().await;
        let mock = Path::new(env!("CARGO_MANIFEST_DIR")).join("tools/coverage/mock_portal.py");
        let portal = Command::new("python3")
            .arg("-I")
            .arg(mock)
            .env("DBUS_SESSION_BUS_ADDRESS", &bus.address)
            .env("XDG_RUNTIME_DIR", &bus.dir)
            .env("OST_MOCK_PORTAL_REQUIRE_REGISTRATION", "1")
            .spawn()
            .expect("python3 with the D-Bus and GLib bindings");
        bus.children.push(portal);
        let names = zbus::fdo::DBusProxy::new(&c).await.expect("the bus");
        let name = zbus::names::BusName::try_from("org.freedesktop.portal.Desktop").unwrap();
        for _ in 0..200 {
            if names.name_has_owner(name.clone()).await.unwrap_or(false) {
                return bus;
            }
            tokio::time::sleep(Duration::from_millis(50)).await;
        }
        panic!("the mock portal didn't come up");
    }

    async fn connect(&self) -> zbus::Connection {
        for _ in 0..200 {
            let made = zbus::connection::Builder::address(self.address.as_str())
                .build()
                .await;
            if let Ok(c) = made {
                return c;
            }
            tokio::time::sleep(Duration::from_millis(50)).await;
        }
        panic!("the private bus didn't come up");
    }
}

impl Drop for Bus {
    fn drop(&mut self) {
        for c in self.children.iter_mut().rev() {
            let _ = c.kill();
            let _ = c.wait();
        }
        let _ = std::fs::remove_dir_all(&self.dir);
    }
}

/// The Flatpak reads its sign-in with the Secret portal's secret at every
/// start, before anything else asks a portal. The screen share, the camera
/// and the call keys, which ask on ashpd's one shared connection, still get
/// their portal after it. In a child process: that connection is made once
/// per process, and the session bus is the environment's.
#[tokio::test]
#[cfg_attr(
    not(ost_coverage),
    ignore = "needs dbus-daemon and the mock portal (the Coverage job's fixtures)"
)]
async fn the_other_portals_still_answer_after_the_secret_was_read() {
    let bus = Bus::start().await;
    let out = tokio::process::Command::new(std::env::current_exe().unwrap())
        .args([
            "--exact",
            "config::portal_secret::bus_tests::secret_then_other_portals_child",
            "--ignored",
            "--nocapture",
        ])
        .env("DBUS_SESSION_BUS_ADDRESS", &bus.address)
        .env("OST_TEST_SECRET_CHILD", "1")
        .output()
        .await
        .unwrap();
    let said = String::from_utf8_lossy(&out.stdout);
    let said = format!("{said}{}", String::from_utf8_lossy(&out.stderr));
    assert!(out.status.success(), "{said}");
    assert!(
        said.contains("1 passed"),
        "the child test didn't run: {said}"
    );
}

#[test]
#[ignore = "run by the_other_portals_still_answer_after_the_secret_was_read, in a child process"]
fn secret_then_other_portals_child() {
    if std::env::var_os("OST_TEST_SECRET_CHILD").is_none() {
        return;
    }
    let secret = retrieve().expect("the mock portal's secret");
    assert_eq!(secret, (0..64).collect::<Vec<u8>>());
    // OST's runtime, as at every start.
    let rt = tokio::runtime::Runtime::new().unwrap();
    let present = rt.block_on(async {
        let asked = async {
            ashpd::register_host_app(ashpd::AppID::try_from(APP_ID).unwrap()).await?;
            ashpd::desktop::camera::Camera::new()
                .await?
                .is_present()
                .await
        };
        tokio::time::timeout(Duration::from_secs(10), asked).await
    });
    assert!(
        matches!(present, Ok(Ok(true))),
        "the camera's portal after the secret's: {present:?}"
    );
}
