#!/bin/bash
# TASK-1208 (a draft that didn't roam goes again): cargo check first, stop when it fails; clippy as CI; both crates'
# unit tests, counted; then drills.py puts sixteen drills in, each behind DRILL=<id>: one build, a control with DRILL unset, one run of
# the drafts' tests for each. A red base or control doesn't stop the drills. Every line of results.txt is from here.
set -u
R=$PWD/results.txt
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
# The packages and targets of every test run. ost-desktop has no library: with it ALONE, --lib is an error and nothing runs (t1366).
#   the desktop alone:  PK="-p ost-desktop --bins"      both crates:  PK="-p teams-cli -p ost-desktop --lib --bins"
PK="-p teams-cli -p ost-desktop --lib --bins"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> $R; }
echo "HEAD $(git rev-parse HEAD) cores $(nproc)" > $R
rustc --version >> $R
s fetch; cargo fetch --locked > .fetch.log 2>&1; echo "fetch-exit $?" >> $R; tail -3 .fetch.log >> $R
s check
off cargo check --offline --locked -p teams-cli -p ost-desktop --all-targets --features "$F" > .check.log 2>&1; k=$?; echo "check-exit $k" >> $R
[ $k = 0 ] || { grep -E -A12 "^error" .check.log | head -150 >> $R; s "does not compile: nothing else run"; s end; exit 0; }
s clippy
off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .c1.log 2>&1; echo "clippy-workspace-exit $?" >> $R
grep -E -A12 "^error" .c1.log | head -100 >> $R
off cargo clippy --offline --locked -p ost-desktop --features test-harness --all-targets -- -D warnings > .c2.log 2>&1; echo "clippy-harness-exit $?" >> $R
grep -E -A12 "^error" .c2.log | head -100 >> $R
run_t() { # name, env, cargo test args
  local n=$1 e=$2; shift 2
  s "$n"
  off env "$e" cargo test --offline --locked $PK --features "$F" --no-fail-fast "$@" > ".t-$n.log" 2>&1; local rc=$?
  echo "$n-exit $rc" >> $R
  echo "<<<LOG $n" >> $R
  grep -E "^running [0-9]+ tests|^test .*FAILED$|^test result|^error|panicked at|^failures:" ".t-$n.log" | head -200 >> $R
  grep -A12 "panicked at" ".t-$n.log" | grep -v '^--$' | cut -c1-600 | sed 's/^/MSG /' | head -100 >> $R
  echo ">>>LOG $n" >> $R
  local c; c=$(grep -cE '^test .* \.\.\. (ok|FAILED)$' ".t-$n.log"); echo "tests ran $n: $c" >> $R
  [ "$c" -gt 0 ] || echo "NOTHING RAN in $n: not a result" >> $R
  return $rc
}
run_t base NODRILL=1
if python3 drills.py in >> $R 2>&1; then
  for d in control $(python3 drills.py ids); do run_t $d DRILL=$d -- chat_retry:: api::drafts:: roam_step:: roam_again:: draft_boxes::; done
else echo "drills: edit failed" >> $R; fi
python3 drills.py back || echo "drills: put back FAILED" >> $R
echo "left over: $(git diff --name-only -- src desktop | wc -l)" >> $R
s end
