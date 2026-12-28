#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# TASK-1401: does it compile, format, CI's two clippys, the desktop's tests, CI's QML lint, the QML tests round the changed files; then the
# right-to-left test, pictures of fields and the cost of a start, with this code and with main's i18n.cpp. Every line of results.txt
# comes from here; the pictures go into pics.tgz. No git command here writes.
set -u; R=$PWD/results.txt; BASE=47aacbaec3; C=desktop/src/i18n.cpp; X=ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> "$R"; }
echo "HEAD $(git rev-parse HEAD) parent $(git rev-parse HEAD^) cores $(nproc) $(rustc --version) qt $(/usr/lib/qt6/bin/qmake6 -query QT_VERSION)" > "$R"
s packages; sh tools/ci/apt-install.sh install -y -q --no-install-recommends dbus-daemon python3-pil > .t-apt.log 2>&1; echo "install-exit $?" >> "$R"
echo "$(for c in dbus-run-session python3 fc-list; do echo "$c: $(command -v $c || echo MISSING);"; done | tr '\n' ' ') PIL: $(python3 -c 'import PIL; print(PIL.__version__)' 2>&1 | tail -1); fonts with Arabic: $(fc-list :lang=ar family 2>/dev/null | sort -u | paste -sd, | cut -c1-160)" >> "$R"
s fetch; cargo fetch --locked > .t-fetch.log 2>&1; echo "fetch-exit $?" >> "$R"
s fmt; cargo fmt --all --check > .t-fmt.log 2>&1; echo "fmt-exit $?" >> "$R"; head -40 .t-fmt.log >> "$R"

build() { s "build $1"; off cargo build --offline --locked -p ost-desktop --features test-harness > ".t-build-$1.log" 2>&1; local e=$?; echo "build-$1-exit $e" >> "$R"
  [ $e = 0 ] || { grep -A12 "^error\|error:" ".t-build-$1.log" | cut -c1-300 | head -80 >> "$R"; return 1; }
  cp target/debug/ost-desktop "order/$1"; echo "binary $1 $(sha256sum < "order/$1" | cut -c1-16)" >> "$R"; }
build new || { echo "does not compile: nothing else run" >> "$R"; echo end >> "$R"; exit 1; }
mkdir -p .keep; cp $C .keep/new.cpp; git --no-optional-locks show $BASE:$C > .keep/old.cpp
cp .keep/old.cpp $C; build old; cp .keep/new.cpp $C; touch $C; echo "i18n.cpp put back: $(git --no-optional-locks status --porcelain -- src desktop tools | wc -l) file(s) differ" >> "$R"

python3 order/madeup.py order/ar-sa.json >> "$R" 2>&1; cd order || exit 2; export QTWEBENGINE_DISABLE_SANDBOX=1
s "the right-to-left test"; mkdir -p t/ost; echo '{"regionalFollowOs":"false","appLanguage":"en-us"}' > t/ost/desktop.json
for b in new old; do [ -x "$b" ] && for l in en_US ar_SA; do
  off XDG_CONFIG_HOME="$PWD/t" OST_NO_KEYRING=1 LC_ALL=$l.UTF-8 QT_IM_MODULE=compose QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 120 "./$b" --rtl-text-test > "t/$b-$l.log" 2>&1
  echo "RTLTEST $b $l exit $? ok $(grep -c 'RTLTEXT ok' "t/$b-$l.log") fail $(grep -c 'RTLTEXT FAIL' "t/$b-$l.log") $(grep -o 'RTLTEXT input.*' "t/$b-$l.log")" >> "$R"; done; done
grep -h "RTLTEXT FAIL" t/new-*.log | cut -c1-240 >> "$R"; grep -q "RTLTEXT ok" t/new-en_US.log || tail -n 20 t/new-en_US.log | cut -c1-240 >> "$R"
s "pictures"
for b in new old; do [ -x "$b" ] && for l in en_US ar_SA; do off LOOK_LANG=ar-sa LOOK_SYSTEM=$l timeout -k 10 340 bash run-look.sh "./$b" "out-$b-$l" >> "$R" 2>&1; done; done
for b in new old; do [ -x "$b" ] && off LOOK_LANG=en-us LOOK_SYSTEM=en_US timeout -k 10 340 bash run-look.sh "./$b" "out-$b-ltr" >> "$R" 2>&1; done
for p in out-new-ltr/shots/*.png; do cmp "$p" "out-old-ltr/shots/${p##*/}" > /dev/null 2>&1 && echo "SAME ${p##*/}" || echo "DIFFERENT ${p##*/}"; done >> "$R"
python3 pics.py ../pics.tgz out-new-en_US out-new-ar_SA out-old-en_US out-old-ar_SA out-new-ltr >> "$R" 2>&1; echo "pics.tgz $(wc -c < ../pics.tgz) bytes $(sha256sum < ../pics.tgz | cut -c1-16)" >> "$R"
s "what a start costs"; mkdir -p cost-i18n; cp ar-sa.json cost-i18n/; off python3 cost.py >> "$R" 2>&1
cd ..

clippy() { local n=$1 rc; shift; s "clippy $n"; off cargo clippy --offline --locked "$@" -- -D warnings > ".t-clippy-$n.log" 2>&1; rc=$?
  echo "clippy-$n-exit $rc; error lines $(grep -c '^error' ".t-clippy-$n.log")" >> "$R"; grep -A12 "^error" ".t-clippy-$n.log" | cut -c1-220 | head -80 >> "$R"; }
clippy workspace --workspace --all-targets
clippy harness -p ost-desktop --all-targets --features test-harness
s "the desktop's tests"; off cargo test --offline --locked -p ost-desktop --features "$X" --bins --no-fail-fast > .t-test.log 2>&1
{ echo "tests-exit $?"; echo "ran: $(grep -cE '^test .* \.\.\. (ok|FAILED)$' .t-test.log), failed: $(grep -cE '^test .* \.\.\. FAILED$' .t-test.log)"
  grep -E "^test result|^test .*FAILED|^error" .t-test.log | cut -c1-200 | head -40; grep -A6 "panicked at" .t-test.log | cut -c1-300 | head -40; } >> "$R"
s "QML lint, as CI"; off bash tools/lint/lint.sh qml > .t-qmllint.log 2>&1; echo "qml-lint-exit $?" >> "$R"; tail -4 .t-qmllint.log | cut -c1-300 >> "$R"
s "QML tests"; off bash tools/ci/qml-tests.sh desktop/tests/tst_popup_start.qml desktop/tests/tst_*recap*.qml > .t-qml.log 2>&1; { echo "qml-tests-exit $?"; grep -E "^Totals|^::error|^all |^FAIL!" .t-qml.log | cut -c1-220 | head -40; } >> "$R"
s end; echo end >> "$R"
