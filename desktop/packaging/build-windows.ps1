# SPDX-License-Identifier: MIT
[CmdletBinding()]
param(
    [string]$QtRoot = $env:QT_ROOT_DIR,
    [string]$OpenSSL = $env:OPENSSL_DIR,
    [string]$FFmpegRoot = $env:FFMPEG_ROOT
)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '../..')
try {
    $env:QMAKE = (Resolve-Path -LiteralPath (Join-Path $QtRoot 'bin/qmake.exe')).Path
    $env:OPENSSL_DIR = (Resolve-Path -LiteralPath $OpenSSL).Path
    $env:FFMPEG_INCLUDE_DIR = (Resolve-Path -LiteralPath (Join-Path $FFmpegRoot 'include')).Path
    $env:OPENSSL_LIBS = 'libssl:libcrypto'
    $env:OPENSSL_STATIC = '1'
    $env:OST_NO_QMLCACHE = '1'
    $env:CARGO_PROFILE_DEV_DEBUG = '0'
    $oldPath = $env:Path
    $bin = Split-Path $env:QMAKE
    $env:Path = "$bin;$env:Path"
    cargo build --locked -p ost-desktop
    if ($LASTEXITCODE) { throw 'OST build failed' }
    $target = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { 'target' }
    $dest = Join-Path $target 'OST-windows-x64'
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $target 'debug/ost-desktop.exe') -Destination $dest
    $exe = Join-Path $dest 'ost-desktop.exe'
    & (Join-Path $bin 'windeployqt.exe') --release --qmldir desktop/qml --webenginequick --multimedia $exe
    if ($LASTEXITCODE) { throw 'Qt deployment failed' }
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
    if ($oldPath) { $env:Path = $oldPath }
    Pop-Location
}
