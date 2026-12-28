#!/bin/bash
# TASK-1410 (the echo canceller stays until the last call's media ends): cargo check first, stop when it fails; clippy as CI; the
# calling library's unit tests once, the three new tests five times; then drills.py puts three drills in behind DRILL=D1..D3: one
# build, a control with DRILL unset, one run with each, one test at a time (the tests share the processor). Every line of
# results.txt is from here.
set -u
R=$PWD/results.txt
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> $R; }
echo "HEAD $(git rev-parse HEAD) cores $(nproc)" > $R
rustc --version >> $R
s fetch; cargo fetch --locked > .fetch.log 2>&1; echo "fetch-exit $?" >> $R; tail -3 .fetch.log >> $R
s check
off cargo check --offline --locked -p teams-cli -p ost-desktop --all-targets --features "$F" > .check.log 2>&1; k=$?; echo "check-exit $k" >> $R
[ $k = 0 ] || { grep -E -A12 "^error" .check.log | head -150 >> $R; s "does not compile: nothing else run"; s end; exit 0; }
s fmt; cargo fmt --all -- --check > .fmt.log 2>&1; echo "fmt-exit $?" >> $R; head -40 .fmt.log >> $R
s clippy
off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .c1.log 2>&1; echo "clippy-workspace-exit $?" >> $R
grep -E -A12 "^error" .c1.log | head -100 >> $R
off cargo clippy --offline --locked -p ost-desktop --features test-harness --all-targets -- -D warnings > .c2.log 2>&1; echo "clippy-harness-exit $?" >> $R
grep -E -A12 "^error" .c2.log | head -100 >> $R
run_t() { # name, env, cargo test args
  local n=$1 e=$2; shift 2
  s "$n"
  off env "$e" cargo test --offline --locked -p teams-cli --features "audio,video,screencast,test-support" --lib --no-fail-fast "$@" > ".t-$n.log" 2>&1; local rc=$?
  echo "$n-exit $rc" >> $R
  echo "<<<LOG $n" >> $R
  grep -E "^running [0-9]+ tests|^test .*FAILED$|^test result|^error|panicked at|^failures:" ".t-$n.log" | head -200 >> $R
  grep -A12 "panicked at" ".t-$n.log" | grep -v '^--$' | cut -c1-600 | sed 's/^/MSG /' | head -100 >> $R
  echo ">>>LOG $n" >> $R
  echo "tests ran $n: $(grep -cE '^test .* \.\.\. (ok|FAILED)$' ".t-$n.log")" >> $R
  return $rc
}
NEW="the_last_session_that_ends_takes_the_processor back_from_a_room_the_echo_canceller_runs moved_to_another_meeting_the_echo_canceller_runs"
run_t base NODRILL=1 -- calling::
for n in $NEW; do echo "new test in base: $(grep -E "^test .*$n" .t-base.log)" >> $R; done
for i in 1 2 3 4 5; do run_t repeat$i NODRILL=1 -- --test-threads=1 $NEW; done
if python3 drills.py in >> $R 2>&1; then
  for d in control D1 D2 D3; do run_t $d DRILL=$d -- --test-threads=1 $NEW; done
else echo "drills: edit failed" >> $R; fi
python3 drills.py back || echo "drills: put back FAILED" >> $R
echo "left over: $(git diff --name-only -- src desktop | wc -l)" >> $R
s end
