#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# TASK-1387 after its review: format, the engine's tests, two drills on the emoji tests, CI's clippy. Every line of results.txt comes
# from here. No git command here writes.
set -u; R=$PWD/results.txt; F=src/api/emoticons.rs
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> "$R"; }
echo "HEAD $(git rev-parse HEAD) parent $(git rev-parse HEAD^) cores $(nproc) $(rustc --version)" > "$R"
s fetch; cargo fetch --locked > .t-fetch.log 2>&1; echo "fetch-exit $?" >> "$R"
s fmt; cargo fmt --all --check > .t-fmt.log 2>&1; echo "fmt-exit $?" >> "$R"; head -40 .t-fmt.log >> "$R"
t() { local n=$1; shift; s "tests, $n"; off cargo test --offline --locked -p teams-cli --lib --no-fail-fast -- "$@" > ".t-$n.log" 2>&1
  { echo "$n-exit $?"; grep -E "^test result|^error" ".t-$n.log" | head -20; grep -E "^test .*(catalogue|FAILED)" ".t-$n.log" | cut -c1-160; grep -A4 "panicked at" ".t-$n.log" | cut -c1-240 | head -24; } >> "$R"; }
t new
grep -q "^test result" .t-new.log || { grep -A12 "^error" .t-new.log | cut -c1-300 | head -80 >> "$R"; echo "does not compile: nothing else run" >> "$R"; echo end >> "$R"; exit 1; }
cp $F .keep.rs
patch -R -p1 < order/before.patch >> "$R" 2>&1; cmp -s $F .keep.rs && echo "drill before: NOT CHANGED" >> "$R"; t before emoticons
cp .keep.rs $F; sed -i 's/e\.status() == Some(reqwest::StatusCode::NOT_FOUND)/e.status().is_some()/' $F; cmp -s $F .keep.rs && echo "drill any-refusal: NOT CHANGED" >> "$R"; t any-refusal emoticons
cp .keep.rs $F; touch $F; echo "put back: $(git --no-optional-locks status --porcelain -- src desktop tools | wc -l) file(s) differ" >> "$R"
s "clippy, as CI"; off cargo clippy --offline --locked --workspace --all-targets -- -D warnings > .t-clippy.log 2>&1; echo "clippy-exit $?; error lines $(grep -c '^error' .t-clippy.log)" >> "$R"; grep -A12 "^error" .t-clippy.log | cut -c1-220 | head -60 >> "$R"
s end; echo end >> "$R"
