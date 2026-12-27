// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! The sign-in in the desktop keyring over a restart of the session's
//! message bus, and of the keyring alone: a private bus with a stand-in
//! keyring on it (tools/coverage/mock_secret_service.py), stopped and
//! started again by the test. Ignored unless built for the Coverage workflow (`--cfg
//! ost_coverage`, which installs dbus-daemon and Python's D-Bus, GLib and
//! cryptography bindings); elsewhere, run with `--include-ignored`.

use super::*;
use std::process::{Child, Command};

/// The folder of the test's bus, in the process the test runs itself in.
const FOLDER: &str = "OST_TEST_KEYRING_RESTART";

/// A program that ends when it's dropped.
struct Running(Child);

impl Drop for Running {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn tools() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("tools/coverage")
}

/// The private bus, in `dir`.
fn start_bus(dir: &Path) -> Running {
    let _ = fs::remove_file(dir.join("bus"));
    let bus = Command::new("dbus-daemon")
        .arg(format!(
            "--config-file={}",
            tools().join("private-bus.conf").display()
        ))
        .arg(format!("--address=unix:path={}", dir.join("bus").display()))
        .args(["--nofork", "--nopidfile"])
        .spawn()
        .expect("dbus-daemon (the Coverage job installs it)");
    let bus = Running(bus);
    wait_for("the private bus", || dir.join("bus").exists());
    bus
}

/// The stand-in keyring on that bus, with nothing in it.
fn start_keyring() -> Running {
    let keyring = Command::new("python3")
        .arg("-I")
        .arg(tools().join("mock_secret_service.py"))
        .spawn()
        .expect("python3 with the D-Bus bindings");
    let keyring = Running(keyring);
    wait_for("the stand-in keyring", || ask("Reset()").is_some());
    keyring
}

fn wait_for(what: &str, there: impl Fn() -> bool) {
    for _ in 0..200 {
        if there() {
            return;
        }
        std::thread::sleep(std::time::Duration::from_millis(50));
    }
    panic!("{what} didn't come up");
}

/// The stand-in's control interface: `call`'s answer as text.
fn ask(call: &str) -> Option<String> {
    let script = format!(
        "import dbus; k = dbus.Interface(dbus.SessionBus().get_object('org.freedesktop.secrets', '/org/ost/MockSecrets'), 'org.ost.MockSecrets'); r = k.{call}; print('' if r is None else '\\n'.join(map(str, r)))"
    );
    let out = Command::new("python3")
        .args(["-I", "-c", &script])
        .output()
        .expect("python3 with the D-Bus bindings");
    out.status
        .success()
        .then(|| String::from_utf8_lossy(&out.stdout).trim().to_owned())
}

/// What the keyring holds for `account`.
fn stored(account: &str) -> String {
    ask(&format!(
        "Stored({{'service': '{KEYRING_SERVICE}', 'username': '{account}'}})"
    ))
    .expect("the stand-in keyring")
}

/// A sign-in renewed after the restart is in the keyring, and signing out
/// removes it; the same after a restart of the keyring alone. In a process of its own: the keyring's store finds the bus
/// in the environment, and opens once per process.
#[test]
#[cfg_attr(
    not(ost_coverage),
    ignore = "needs dbus-daemon and Python's D-Bus bindings (the Coverage job's fixtures)"
)]
fn the_keyring_is_there_again_after_the_message_bus_was_restarted() {
    let Some(dir) = std::env::var_os(FOLDER).map(PathBuf::from) else {
        let dir = std::env::temp_dir().join(format!("ost-keyring-bus-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("a scratch directory");
        let out = Command::new(std::env::current_exe().expect("this test's program"))
            .args([
                "config::restart_tests::the_keyring_is_there_again_after_the_message_bus_was_restarted",
                "--exact",
                "--include-ignored",
                "--nocapture",
            ])
            .env(FOLDER, &dir)
            .env(
                "DBUS_SESSION_BUS_ADDRESS",
                format!("unix:path={}", dir.join("bus").display()),
            )
            .output()
            .expect("the test in its own process");
        let _ = fs::remove_dir_all(&dir);
        let said = String::from_utf8_lossy(&out.stdout) + String::from_utf8_lossy(&out.stderr);
        assert!(
            out.status.success() && said.contains("1 passed"),
            "in its own process: {}\n{said}",
            out.status
        );
        return;
    };
    let bus = start_bus(&dir);
    let keyring = start_keyring();
    keyring_store_off_tokio();
    let account = "restarted";
    let entry = keyring::Entry::new(KEYRING_SERVICE, account).expect("the keyring's store");
    SecretStore::set(&entry, "before").expect("saved");
    assert_eq!(stored(account), "before");
    drop(keyring);
    drop(bus);
    assert!(SecretStore::get(&entry).is_err(), "no keyring");
    // (The stand-in keeps nothing over its end.)
    let again = |renewed: &str| {
        assert_eq!(SecretStore::get(&entry), Ok(None), "before {renewed}");
        SecretStore::set(&entry, renewed).expect(renewed);
        assert_eq!(stored(account), renewed);
        assert_eq!(SecretStore::get(&entry), Ok(Some(renewed.to_owned())));
        SecretStore::delete(&entry).expect(renewed);
        assert_eq!(stored(account), "", "after {renewed}");
    };
    let _bus = start_bus(&dir);
    let keyring = start_keyring();
    again("renewed after the bus");
    drop(keyring);
    let _keyring = start_keyring();
    again("renewed after the keyring");
}
