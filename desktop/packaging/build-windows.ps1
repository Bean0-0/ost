# SPDX-License-Identifier: MIT
[CmdletBinding()]
param(
    [string]$QtRoot = $env:QT_ROOT_DIR,
    [string]$OpenSSL = $env:OPENSSL_DIR,
    [string]$FFmpegRoot = $env:FFMPEG_ROOT,
    # For editing OST: quick rebuilds, no package (docs/platforms.md).
    [switch]$Fast
)
$ErrorActionPreference = 'Stop'
# Without NASM, openh264 silently builds without SIMD: video encodes 3-4x slower.
if (-not (Get-Command nasm -ErrorAction SilentlyContinue)) { throw 'Put nasm.exe on PATH (winget install NASM.NASM)' }
Push-Location (Join-Path $PSScriptRoot '../..')
try {
    $env:QMAKE = (Resolve-Path -LiteralPath (Join-Path $QtRoot 'bin/qmake.exe')).Path
    $env:OPENSSL_DIR = (Resolve-Path -LiteralPath $OpenSSL).Path
    $env:FFMPEG_INCLUDE_DIR = (Resolve-Path -LiteralPath (Join-Path $FFmpegRoot 'include')).Path
    $env:OPENSSL_LIBS = 'libssl:libcrypto'
    $env:OPENSSL_STATIC = '1'
    $oldPath = $env:Path
    $bin = Split-Path $env:QMAKE
    $env:Path = "$bin;$env:Path"
    if ($Fast) {
        $env:OST_NO_QMLCACHE = '1'
        $env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = 'rust-lld.exe'
        if (Get-Command sccache -ErrorAction SilentlyContinue) { $env:RUSTC_WRAPPER = 'sccache' }
        cargo build --profile fast --locked -p ost-desktop
        if ($LASTEXITCODE) { throw 'OST build failed' }
        $target = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { 'target' }
        $exe = Join-Path $target 'fast/ost-desktop.exe'
        & $exe --version
        if ($LASTEXITCODE) { throw 'OST startup failed' }
        Write-Output "Built $exe (run it with $bin on PATH)"
        return
    }
    cargo build --release --locked -p ost-desktop
    if ($LASTEXITCODE) { throw 'OST build failed' }
    $target = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { 'target' }
    $dest = Join-Path $target 'OST-windows-x64'
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $target 'release/ost-desktop.exe') -Destination $dest
    $exe = Join-Path $dest 'ost-desktop.exe'
    & (Join-Path $bin 'windeployqt.exe') --release --qmldir desktop/qml --webenginequick --multimedia $exe
    if ($LASTEXITCODE) { throw 'Qt deployment failed' }
    # Drop what OST never loads: DevTools UI and non-English WebEngine strings.
    Remove-Item -ErrorAction SilentlyContinue (Join-Path $dest 'resources/qtwebengine_devtools_resources.pak')
    Get-ChildItem -ErrorAction SilentlyContinue (Join-Path $dest 'translations/qtwebengine_locales') -Exclude 'en-US.pak' | Remove-Item
    Copy-Item -Path (Join-Path $FFmpegRoot 'bin/*.dll') -Destination $dest
    Copy-Item -LiteralPath (Join-Path $FFmpegRoot 'bin/ffmpeg.exe') -Destination $dest
    Copy-Item -LiteralPath LICENSE,desktop/THIRD-PARTY-NOTICES.md -Destination $dest
    $ffLicense = Join-Path $FFmpegRoot 'LICENSE.txt'
    if (Test-Path -LiteralPath $ffLicense) {
        Copy-Item -LiteralPath $ffLicense -Destination (Join-Path $dest 'LICENSE-FFmpeg.txt')
    }
    $env:Path = $oldPath
    & $exe --version
    if ($LASTEXITCODE) { throw 'OST startup failed' }
    Write-Output "Built $exe"
} finally {
    # A shipping build from the same shell mustn't inherit these.
    if ($Fast) { Remove-Item -ErrorAction SilentlyContinue Env:OST_NO_QMLCACHE, Env:RUSTC_WRAPPER, Env:CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER }
    if ($oldPath) { $env:Path = $oldPath }
    Pop-Location
}
