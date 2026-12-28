#!/bin/bash
# shellcheck disable=SC2086,SC2129,SC3043  # (kept short; not part of the tree under test)
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
#
# Pull requests and the branches that wait (35 changes, heads.txt) joined on main 4e6fc3a1b8: CI's Rust check, both
# Clippy runs, the QML lint and tests, the Node tests and the Rust tests. Writes results.txt by itself.
set -u
R=results.txt
F="ost-desktop/test-harness,teams-cli/audio,teams-cli/video,teams-cli/screencast,teams-cli/test-support"
off() { env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy "$@"; }
s() { echo "== $(date -u +%T) $*" >> $R; }
k() { local n=$1; shift; s "$n"; "$@" > ".l-$n" 2>&1; echo "$n-exit $?" >> $R
  sed 's/\x1b\[[0-9;]*m//g' ".l-$n" | grep -v 'ost-desktop@' | grep -E -A8 '^test .*FAILED|panicked at|^(warning|error)(\[|:)|^FAIL|::error' | head -200 >> $R
  sed 's/\x1b\[[0-9;]*m//g' ".l-$n" | grep -E '^test result|QML test files|^# (pass|fail|tests)|^qmllint: ' >> $R
  tail -n 4 ".l-$n" >> $R; }
echo "HEAD $(git rev-parse HEAD) parent $(git rev-parse HEAD^) cores $(nproc)" > $R
rustc --version >> $R
s fetch; cargo fetch --locked > .l-fetch 2>&1; echo "fetch-exit $?" >> $R
k check off cargo check --offline --locked -p teams-cli -p ost-desktop -p ost-vfx --features "$F" --all-targets
if ! grep -q '^check-exit 0$' $R; then
  # The last five changes (heads.txt) were never built together with the others: without them, once more. No git command writes.
  A=a88e515b806c25cd23fd413c31c1d1470143152a B=4d219848153f948ade3622e4d49524a66afc8da3
  s "FALLBACK: the tree without the last five changes, $A"
  git --no-optional-locks diff --name-only --diff-filter=A $A $B > .added; git --no-optional-locks diff --name-only --diff-filter=ad $A $B > .changed
  git --no-optional-locks diff --name-only --diff-filter=D $A $B >> .changed
  xargs -d '\n' rm -f < .added; xargs -d '\n' git archive $A < .changed | tar -x -m
  echo "fallback: $(git --no-optional-locks diff --name-only $A -- src desktop | wc -l) files of src and desktop differ from $A" >> $R
  k check-fallback off cargo check --offline --locked -p teams-cli -p ost-desktop -p ost-vfx --features "$F" --all-targets
  if ! grep -q '^check-fallback-exit 0$' $R; then s "the joint tree doesn't compile: nothing else run"; s end; exit 0; fi
fi
k qmltypes sh -c 'python3 tools/lint/backend_qmltypes.py --check target/cxxqt/qml_modules/com/ost/desktop/plugin.qmltypes'
k fmt cargo fmt --all -- --check
k ci-paths python3 tools/ci/test_ci_paths.py
for l in tasks qmltext changelog spdx apt curl cov; do k lint-$l sh tools/lint/lint.sh $l; done
# (lint.sh py's checks without Ruff, which the container may not have: the text lint went red on main when two green
# pull requests met, 2026-12-28.)
k text-ids python3 tools/lint/text_ids.py
for t in tools/lint/test_text_ids.py desktop/test_third_party_notices.py desktop/i18n/test_l10n.py; do k "py-$(basename $t .py)" python3 -m unittest $t; done
k icons python3 desktop/third_party_notices.py --check-icons
command -v ruff >/dev/null && k ruff ruff check .
command -v shellcheck >/dev/null && k shellcheck sh tools/lint/lint.sh sh
k clippy off cargo clippy --offline --locked --workspace --all-targets -- -D warnings
k clippy-harness off cargo clippy --offline --locked -p ost-desktop --all-targets --features test-harness -- -D warnings
# (The Rust tests before the slow QML lint.)
k rust-tests off cargo test --offline --locked -p teams-cli -p ost-desktop -p ost-vfx --features "$F" --lib --bins --no-fail-fast
k qmllint sh tools/lint/lint.sh qml
k qml-tests sh tools/ci/qml-tests.sh
k node bash -c "node --test desktop/tests/*.test.mjs"
s end
