# Build and run the Qt desktop

Use the `cross-platform` branch of [Bean0-0/ost](https://github.com/Bean0-0/ost/tree/cross-platform).
All three builds use OST's existing QML screens, Rust engine and call signaling.
Windows and macOS support is experimental. No Microsoft account is needed for the startup checks.

Use current stable Rust, a native C++ toolchain, CMake and Python 3. The commands below
run from the checkout root. The builds use Qt 6.10.3. `OST_NO_QMLCACHE=1` leaves the
QML bundled and lets Qt compile it at runtime, avoiding the large generated C++ build.
Leave the variable unset to keep upstream's ahead-of-time compilation.

## Windows x64

Install Visual Studio C++ build tools with the Windows SDK, Rust MSVC, NASM, and vcpkg.
NASM must be on `PATH`: without it openh264 builds without SIMD and calls use far more CPU.
Use a shared FFmpeg 8.1 development build with `include`, `bin/ffmpeg.exe` and
the matching DLLs. The [native build workflow](../.github/workflows/desktop-platforms.yml)
uses BtbN's Windows LGPL shared archive. Unpack it and adjust the last path below.

~~~powershell
python -m pip install aqtinstall
python -m aqt install-qt windows desktop 6.10.3 win64_msvc2022_64 -O C:\Qt -m qtmultimedia qtshadertools qtwebengine qtwebchannel qtpositioning qtpdf qtimageformats qt5compat qtwebsockets
vcpkg install openssl:x64-windows-static-md
$env:QT_ROOT_DIR = 'C:\Qt\6.10.3\msvc2022_64'
$env:OPENSSL_DIR = "$env:VCPKG_ROOT\installed\x64-windows-static-md"
$env:FFMPEG_ROOT = 'C:\ffmpeg'
.\desktop\packaging\build-windows.ps1
.\target\OST-windows-x64\ost-desktop.exe --check-web
.\target\OST-windows-x64\ost-desktop.exe
~~~

While editing, add `-Fast`. It skips the package and builds the `fast` profile: libraries
optimized, OST's own crates incremental, QML compiled at runtime. With
[sccache](https://github.com/mozilla/sccache) on `PATH` it also reuses unchanged C++.
A one-line backend edit rebuilt in 72 s instead of 820 s (Ryzen 5 5600X). Don't ship or
benchmark that build.

Keep the generated folder together. The executable needs its Qt plugins, QML modules,
WebEngine helper, libraries and resources. A custom `CARGO_TARGET_DIR` replaces `target`.

## macOS

Install Xcode Command Line Tools, Homebrew and Rust for your Mac's native architecture.

~~~sh
brew install openssl@3 opus nasm ffmpeg pkg-config cmake
python3 -m venv target/qt-tools
target/qt-tools/bin/pip install aqtinstall
target/qt-tools/bin/aqt install-qt mac desktop 6.10.3 clang_64 -O "$HOME/Qt" -m qtmultimedia qtshadertools qtwebengine qtwebchannel qtpositioning qtpdf qtimageformats qt5compat qtwebsockets
export QMAKE="$HOME/Qt/6.10.3/macos/bin/qmake"
bash desktop/packaging/build-macos.sh
target/release/OST.app/Contents/MacOS/ost-desktop --check-web
open target/release/OST.app
~~~

The app is ad hoc signed for local development and depends on the Qt and Homebrew
installations. It has no Developer ID signature or notarization. Allow microphone,
camera or screen access only when you choose to use those features.

## Linux

The [upstream build instructions](desktop.md) and [package dependencies](../desktop/packaging/debian/control)
still apply. With the build dependencies installed on Ubuntu 26.04, use

~~~sh
export QMAKE=/usr/lib/qt6/bin/qmake6
cargo build --locked -p ost-desktop
./target/debug/ost-desktop --check-web
./target/debug/ost-desktop
~~~

## What to check

- `--version` checks executable loading. `--check-web` loads a local HTML page and runs JavaScript through Qt WebEngine.
- Launch normally and check the sign-in window. Sign in to an authorized account, open a chat and switch to a channel.
- Check the device list, microphone meter, speaker output and camera preview before a call. Test both directions with a consenting participant, including mute, camera toggle and hang-up.
- Windows and macOS use CPAL for audio, Sonora for audio processing and FFmpeg for capture. Set `OST_FFMPEG` to an absolute executable path to override detection. Screen sharing requires an explicit **Screen** selection. Windows captures the whole desktop and macOS uses the first screen. Check every visible window before sharing.
- Window selection, system sound sharing, remote control, V4L2 camera adjustments, Linux headset integration, global call shortcuts and Linux D-Bus services have no native equivalent in this port yet. A missing tray host means closing the window quits the app. Linux's sandboxed PDF preview and Copilot code execution are unavailable on the other platforms.
- The [native CI jobs](https://github.com/Bean0-0/ost/actions/workflows/desktop-platforms.yml) build the Qt desktop and check its version on Windows, Linux and both Apple Silicon and Intel Macs. Windows and macOS also run the share picker and synthetic media tests. They do not sign in, open real devices or make calls.
