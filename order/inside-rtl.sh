#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# inside-rtl.sh (started by run-look.sh with LOOK_LANG=<locale> and LOOK_SYSTEM=<en_US|ar_SA>; TASK-1401): OST in that language with
# no account: fields with their hints, then with Arabic, Latin and both written in them; a picture of the window each time.
bin=$1 out=$2 me=$4 n=0
mkdir -p "$XDG_CONFIG_HOME/ost"; chmod 700 "$XDG_CONFIG_HOME" "$XDG_CONFIG_HOME/ost"
printf '{"regionalFollowOs":"false","appLanguage":"%s"}' "$LOOK_LANG" > "$XDG_CONFIG_HOME/ost/desktop.json"; chmod 600 "$XDG_CONFIG_HOME/ost/desktop.json"
mkdir -p "$XDG_CACHE_HOME/ost/i18n"; cp "$me/ar-sa.json" "$XDG_CACHE_HOME/ost/i18n/ar-sa.json"
LC_ALL=${LOOK_SYSTEM:-en_US}.UTF-8 QT_IM_MODULE=compose timeout -k 10 300 "$bin" --theme=light "--rc-commands=$out/cmds" "--shots=$out/shots" > "$out/ost.log" 2>&1 < /dev/null & app=$!
js() { n=$((n + 1)); echo "$n js $*" >> "$out/cmds"; local i; for i in $(seq 40); do grep -q "RC run $n " "$out/ost.log" && break; sleep .25; done; }
file() { local f=$1; shift; local s=(-e "s#@OUT@#$out#g"); while [ $# -gt 0 ]; do s+=(-e "s#@$1@#$2#g"); shift 2; done; js "$(sed "${s[@]}" "$me/$f")"; }
shot() { js "window.contentItem.grabToImage(r => r.saveToFile('$out/shots/$1.png'))"; sleep .5; }
for i in $(seq 160); do grep -q "RC state" "$out/ost.log" && break; kill -0 $app 2>/dev/null || break; sleep .25; done
grep -q "RC state" "$out/ost.log" || { echo "LOOK OST didn't start"; tail -n 15 "$out/ost.log" | cut -c1-300; exit 4; }
js "console.warn('LOOKDIR ' + (Qt.inputMethod.inputDirection === Qt.RightToLeft ? 'right to left' : 'left to right'))"
AR="بحث عن شخص"; LA="Ada Lovelace"
fields() { # <name> <QML> [dialog]: empty, Arabic, Latin, and two lines of both where the field takes them
  file lang-page.js PAGE "$2"; sleep .8; [ "${3:-}" = dialog ] && { file rtl-dialog.js; sleep .8; }
  sleep .5; shot "$1-0-hint"
  file rtl-set.js TEXT "'$AR'"; sleep .5; shot "$1-1-arabic"
  file rtl-set.js TEXT "'$LA'"; sleep .5; shot "$1-2-latin"
  file rtl-set.js TEXT "'$LA' + String.fromCharCode(10) + '$AR'"; sleep .5; shot "$1-3-both"
}
fields people "PersonalPeopleView { anchors.fill: parent }"
fields box "ComposeBox { x: 20; y: 20; width: 640 }"
fields meet "MeetView { anchors.fill: parent; myName: 'Ada Lovelace' }"
fields settings "SettingsView { anchors.fill: parent }"
fields newchat "NewChat { anchors.fill: parent }"
fields report "ReportUserDialog { id: d } Component.onCompleted: { dlg = d; d.show('8:orgid:00000000-0000-0000-0000-000000000002') }" dialog
fields search "TitleBar { width: parent.width; quickSender: QtObject {} }"
fields channel "CreateChannelDialog { id: d } Component.onCompleted: { dlg = d; d.start('19:x', 'Team') }" dialog
fields tag "TagDialog { id: d } Component.onCompleted: { dlg = d; d.startCreate([]) }" dialog
file lang-page.js PAGE "CallsDialPane { width: 379; height: parent.height; mt: ({ callingPolicy: { pstn: true } }) }"; sleep 1; shot dialpad
js "Qt.quit()"
for i in $(seq 40); do kill -0 $app 2>/dev/null || break; sleep .25; done
kill -0 $app 2>/dev/null && { echo "LOOK OST didn't quit"; kill $app; }
wait $app; echo "LOOK $LOOK_LANG $LOOK_SYSTEM OST ended with $?"
grep -aE "is not a type|Cannot |TypeError|ReferenceError|RC .*(error|Error)|app language" "$out/ost.log" | grep -av "RC run" | cut -c1-240 | sort | uniq -c | sort -rn | head -20
grep -a "LOOKDIR" "$out/ost.log" | grep -av "RC run" | sed 's/.*LOOKDIR/LOOKDIR/'
echo "LOOK $LOOK_LANG $LOOK_SYSTEM pictures $(ls "$out/shots" | wc -l)"
