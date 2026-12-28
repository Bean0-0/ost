#!/bin/bash
# shellcheck disable=SC2086,SC2129,SC3043  # (kept short; not part of the tree under test)
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
#
# The merge-back of 0.6.10 (branch mergeback-0.6.10, 4917392a34) merged into main 724093e61f (this commit's parent): CI's Rust check, both Clippy
# runs, the QML lint and tests, the Node tests and the Rust tests, with audio alone too. Writes results.txt by itself.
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
if ! grep -q '^check-exit 0$' $R; then s "the merged tree doesn't compile: nothing else run"; s end; exit 0; fi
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
k rust-audio off cargo test --offline --locked -p teams-cli --lib --features audio --no-fail-fast
k qmllint sh tools/lint/lint.sh qml
k qml-tests sh tools/ci/qml-tests.sh
k node bash -c "node --test desktop/tests/*.test.mjs"
s end
