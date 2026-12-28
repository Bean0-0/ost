#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# run-look.sh <ost-desktop> <out dir> (LOOK_LANG=<locale>, LOOK_SYSTEM=<en_US|ar_SA>): OST's harness build drawn without a screen, with
# no account, a home of its own, no keyring and a bus of its own that can start nothing. Ends by itself.
set -u
bin=$(realpath "$1") out=$2; me=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out/shots" "$out/home/run"; out=$(realpath "$out"); chmod 700 "$out/home/run"; : > "$out/cmds"
export HOME=$out/home XDG_CONFIG_HOME=$out/home/c XDG_CACHE_HOME=$out/home/k XDG_DATA_HOME=$out/home/d XDG_STATE_HOME=$out/home/s XDG_RUNTIME_DIR=$out/home/run
export OST_NO_KEYRING=1 QT_NO_XDG_DESKTOP_PORTAL=1 QTWEBENGINE_DISABLE_SANDBOX=1 BROWSER=/bin/true QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY PULSE_SERVER DBUS_SESSION_BUS_ADDRESS
cat > "$out/bus.conf" <<EOF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><auth>EXTERNAL</auth>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
EOF
exec dbus-run-session --config-file="$out/bus.conf" -- bash "$me/inside-rtl.sh" "$bin" "$out" real "$me"
