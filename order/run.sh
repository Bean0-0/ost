#!/bin/bash
# TASK-1138, each end closes only its own window (tested commit: HEAD's parent): the short run. cargo check, CI's two clippy runs, the
# tests of calls, rings and the exit; if clippy and those are green, 12 drills in three builds, each put back from a copy.
# Every line of results.txt comes from here. The proxy is for fetching only.
set -u
R=$PWD/results.txt
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> "$R"; }
errs() { grep -A12 -E '^error(\[|:)' "$1" | head -90 >> "$R"; }
say() {  # say <log>: its tests, by number and by name
  echo "tests: $(grep -cE '^test \S.* \.\.\. ok$' "$1") ok, $(grep -cE '^test \S.* \.\.\. FAILED$' "$1") failed, $(grep -cE '^test \S.* \.\.\. ignored' "$1") ignored" >> "$R"
  grep -E '^test .*FAILED|^test result' "$1" | sort -u | head -60 >> "$R"; errs "$1"
}
echo "HEAD $(git rev-parse HEAD) parent $(git rev-parse HEAD^) cores $(nproc)" > "$R"
rustc --version >> "$R"
s fetch; cargo fetch --locked > .fetch.log 2>&1; echo "fetch-exit $?" >> "$R"; tail -n 3 .fetch.log >> "$R"
s check; off cargo check --offline --locked -p teams-cli -p ost-desktop -p ost-vfx --all-targets --features "$F" > .check.log 2>&1; c=$?
echo "check-exit $c, warnings $(grep -cE '^warning' .check.log)" >> "$R"; errs .check.log
[ $c = 0 ] || { s end; exit 0; }
s clippy-workspace; off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .clippy1.log 2>&1; echo "clippy-workspace-exit $?" >> "$R"; errs .clippy1.log
s clippy-harness; off cargo clippy --offline --locked -p ost-desktop --all-targets --features test-harness -- -D warnings > .clippy2.log 2>&1; echo "clippy-harness-exit $?" >> "$R"; errs .clippy2.log
s fmt; cargo fmt --all --check > .fmt.log 2>&1; echo "fmt-exit $?" >> "$R"; head -20 .fmt.log >> "$R"
s "the tests of calls, rings and the exit"; off cargo test --offline --locked --no-fail-fast -p ost-desktop --features "$F" --bins -- call ring incoming consult hold exit answer mute window leave identity_mask event_hub > .t-all.log 2>&1; echo "all-exit $?" >> "$R"; say .t-all.log
grep -A4 'panicked at' .t-all.log | grep -v '^--$' | sed 's/^/MSG /' | cut -c1-300 | head -60 >> "$R"
s "the change's own tests by name"
grep -E '^test .*(a_declined_call_goes_though|a_decline_takes_the_call_it_was_for|a_withdrawn_answer_leaves_another|leave_takes_only_the_answer|an_answers_end_leaves_another|a_click_is_kept_while|a_calls_end_is_queued_while|a_click_on_the_waiting_toast|an_end_while_our_answer_is_out|moments_without_a_call_hold|every_placement_and_answer_holds)' .t-all.log >> "$R"
for t in $(grep -E '^test .* \.\.\. FAILED$' .t-all.log | awk '{print $2}' | sort -u); do
  off cargo test --offline --locked --no-fail-fast -p teams-cli -p ost-desktop -p ost-vfx --features "$F" --lib --bins -- --exact "$t" > .again.log 2>&1
  echo "red test alone: $t: $(grep -cE '^test \S+ \.\.\. ok$' .again.log) ok, $(grep -cE '^test \S+ \.\.\. FAILED$' .again.log) failed" >> "$R"; done
if grep -qE '^(clippy-workspace|clippy-harness)-exit [1-9]' "$R" || grep -qE '^test .*(call_waiting|delivered_call|call_teardown).* FAILED$' .t-all.log; then echo "clippy or this change's own tests red: no drills" >> "$R"; s end; exit 0; fi
C="desktop/src/call_waiting.rs desktop/src/call_waiting_logic.rs desktop/src/backend_calling.rs desktop/src/backend.rs"; mkdir -p .keep; for f in $C; do cp "$f" ".keep/${f##*/}"; done
back() { for f in $C; do cp ".keep/${f##*/}" "$f"; touch "$f"; cmp -s ".keep/${f##*/}" "$f" || echo "NOT PUT BACK: $f" >> "$R"; done; }
one() {  # one <group>: the two test files' tests; the section holds what the judge reads
  s "drills $1"; off cargo test --offline --locked -p ost-desktop --features "$F" --bins -- call_waiting call_teardown > ".t-$1.log" 2>&1
  { echo "<<<LOG $1"; grep -vE '^ *(Compiling|Fresh|Running|warning)' ".t-$1.log" | tail -n 400 | cut -c1-400; echo ">>>LOG $1"; } >> "$R"
}
one base
while IFS=: read -r g ps; do
  ok=1; for p in $ps; do git apply "order/$p" >> "$R" 2>&1 || { echo "DOES NOT APPLY: $p" >> "$R"; ok=; }; done
  [ -n "$ok" ] && one "$g" < /dev/null; back
done < <(grep -E '^g[0-9]+:' order/groups.txt)
echo "left over: $(git status --porcelain -- desktop src vfx | wc -l)" >> "$R"
s end
