#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# TASK-1002: each try of a schedule or an edit takes the sign-in as it is then. cargo check first, stop when it fails; every unit
# test of the engine and the desktop; two drills and a control in one build over the scheduled messages' tests; clippy as CI.
# Every line of results.txt is from here.
set -u
HEAD_=439b2ede66a1741a56de92f0067e198a42203f68
R=$PWD/results.txt
E="audio,video,screencast,test-support"
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> "$R"; }
echo "HEAD $(git rev-parse HEAD) code $HEAD_ cores $(nproc)" > "$R"; rustc --version >> "$R"
s fetch; cargo fetch --locked > .fetch.log 2>&1; echo "fetch-exit $?" >> "$R"
s check; off cargo check --offline --locked -p teams-cli -p ost-desktop --all-targets --features "$F" > .check.log 2>&1; k=$?; echo "check-exit $k" >> "$R"
grep -E -A12 "^(error|warning: unused)" .check.log | head -200 >> "$R"
[ "$k" = 0 ] || { s "does not compile: nothing else run"; s end; exit 0; }
run_t() { # engine|desktop, name, DRILL, tests wanted red, cargo test args
  local c=$1 n=$1-$2 d=$3 want=$4; shift 4; s "$n"
  local w=(-p teams-cli --lib --features "$E"); [ "$c" = desktop ] && w=(-p ost-desktop --bin ost-desktop --features "$F" -p teams-cli)
  off env DRILL="$d" cargo test --offline --locked "${w[@]}" --no-fail-fast "$@" > ".t-$n.log" 2>&1 < /dev/null; echo "$n-exit $?" >> "$R"
  grep -E "^running [0-9]+ tests|^test .*FAILED$|^test result|^error" ".t-$n.log" | head -100 >> "$R"
  grep -A6 "panicked at" ".t-$n.log" | grep -v '^--$' | cut -c1-500 | sed 's/^/MSG /' | head -60 >> "$R"
  local ran got; ran=$(grep -cE '^test .* \.\.\. (ok|FAILED)$' ".t-$n.log")
  got=$(grep -E '^test .*FAILED$' ".t-$n.log" | sed -E 's/^test (.*::)?([a-z0-9_]+) \.\.\. FAILED$/\2/' | sort | tr '\n' ' ')
  if [ "$ran" -lt 10 ]; then echo "$n: NOT RUN ($ran tests)" >> "$R"; tail -n 8 ".t-$n.log" | cut -c1-300 >> "$R"
  elif [ "${got% }" = "$want" ]; then echo "$n: as predicted (ran $ran, red: ${got:-none})" >> "$R"
  else echo "$n: NOT AS PREDICTED (ran $ran, red: ${got:-none}, wanted: ${want:-none})" >> "$R"; fi
}
run_t engine all "" ""
run_t desktop all "" ""
TRY=a_try_after_the_wait_takes_the_sign_in_as_it_is_then
OUT=nothing_goes_once_signed_out_while_the_sign_in_is_renewed
OWN=a_message_is_scheduled_only_with_its_own_accounts_sign_in
cp src/api/scheduled.rs clean.rs
if python3 drills.py in >> "$R" 2>&1; then
  run_t engine control "" "" -- scheduled
  run_t engine old old "$TRY $OUT" -- scheduled
  run_t engine late late "$OUT" -- scheduled
  run_t desktop control "" "" -- scheduled
  run_t desktop old old "$OWN" -- scheduled
  python3 drills.py back
fi
cmp src/api/scheduled.rs clean.rs >> "$R" 2>&1 && echo "left over: 0" >> "$R" || echo "LEFT OVER in src/api/scheduled.rs" >> "$R"
touch src/api/scheduled.rs
s clippy
off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .c1.log 2>&1; echo "clippy-workspace-exit $?" >> "$R"; grep -E -A12 "^error" .c1.log | head -100 >> "$R"
off cargo clippy --offline --locked -p ost-desktop --features test-harness --all-targets -- -D warnings > .c2.log 2>&1; echo "clippy-harness-exit $?" >> "$R"; grep -E -A12 "^error" .c2.log | head -100 >> "$R"
s end
