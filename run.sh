#!/bin/bash
# Every line of results.txt comes from here. The proxy is for fetching only. cargo check first, stop when it fails; both
# clippys as CI, with rustc's own errors only (the C++ warnings of the build script start with "warning: ost-desktop@");
# then the named tests on the plain source; then drills.py puts four drills in at once, each behind DRILL=<id>: one build, a
# control with DRILL unset, and one run of the named tests for each id. drills.py back puts the source back.
set -u
R=results.txt
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> $R; }
said() { grep -v 'ost-desktop@' "$1" | grep -E -A12 '^(error|warning)' | head -200 >> $R; }
echo "HEAD $(git rev-parse HEAD) cores $(nproc)" > $R
rustc --version >> $R
s fetch; cargo fetch --locked > .fetch.log 2>&1; echo "fetch-exit $?" >> $R; tail -3 .fetch.log >> $R
s check
off cargo check --offline --locked -p teams-cli -p ost-desktop --all-targets --features "$F" > .check.log 2>&1; rc=$?; echo "check-exit $rc" >> $R
if [ $rc -ne 0 ]; then said .check.log; s end; exit 0; fi
s clippy
off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .c1.log 2>&1; echo "clippy-exit $?" >> $R; said .c1.log
s clippy-harness
off cargo clippy --offline --locked -p ost-desktop --features test-harness --all-targets -- -D warnings > .c2.log 2>&1; echo "clippy-harness-exit $?" >> $R; said .c2.log
run_t() {
  local n=$1; shift
  s "$n"
  off env "$@" cargo test --offline --locked -p teams-cli -p ost-desktop --features "$F" --lib --bins --no-fail-fast -- meeting_options calling_logic calendar_logic identity_mask > ".t-$n.log" 2>&1; local rc=$?
  echo "$n-exit $rc" >> $R
  echo "<<<LOG $n" >> $R
  grep -E "^test .*FAILED|^test result|^error" ".t-$n.log" | head -80 >> $R
  grep -A3 "panicked at" ".t-$n.log" | grep -v '^--$' | cut -c1-300 | sed 's/^/MSG /' | head -40 >> $R
  echo ">>>LOG $n" >> $R
  return $rc
}
run_t base NODRILL=1
for t in a_partly_refused_save_is_an_answer an_answer_confirms_a_value_however_it_is_written \
  an_applys_answer_says_what_was_refused a_failed_options_answer_names_its_meeting; do
  echo "ran $t: $(grep -cE "^test .*$t \.\.\. ok$" .t-base.log)" >> $R
done
if ! python3 drills.py >> $R 2>&1; then echo "drills: edit failed" >> $R; s end; exit 0; fi
git diff --stat -- src desktop | tail -1 | sed 's/^/drills applied: /' >> $R
if run_t control NODRILL=1; then
  for d in r1 r2 r3 r4; do run_t "$d" DRILL="$d"; done
else
  echo "control red: no drill was run" >> $R; grep -A12 "^error" .t-control.log | head -120 >> $R
fi
python3 drills.py back || echo "drills: put back FAILED" >> $R
echo "left over: $(git diff --name-only -- src desktop | wc -l)" >> $R
s end
