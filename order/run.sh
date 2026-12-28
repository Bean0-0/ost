#!/bin/bash
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# In CI's container: order/bin/quick-check on each commit of order/heads.txt ("<commit> <merge base with main>"),
# each in a repository of its own on the container's disk. Writes results.txt: a block for each commit with
# "PASS <commit>", "RED <commit>: <checks>" or "NOT RUN <commit>: <why>"; its last line is "end".
set -u
umask 022 # (the container starts with 0, and a package test refuses folders anybody may write)
src=$PWD out=$PWD/results.txt q=${QC_WORK:-/qc} bin=$PWD/order/bin at_once=$(cat order/at-once.txt 2>/dev/null || echo 1)
mkdir -p "$q/passed" || exit 2
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0='*'
# (Nothing else runs here: no line to wait in, and bin/memguard and bin/qmllint-local are stand-ins without a limit.)
export QUICK_NOLOCK=1 QUICK_PASSED_DIR="$q/passed" QML_DELTA_BOX=off QML_DELTA_CACHE=off TMPDIR="$q"
export QML_DELTA_CI_QMLLINT=${QML_DELTA_CI_QMLLINT:-/usr/lib/qt6/bin/qmllint} CPP_FORMAT_BIN=${CPP_FORMAT_BIN:-$(command -v clang-format)}
common=$(cd "$(git rev-parse --git-common-dir)" && pwd)
v() { LC_ALL=C.UTF-8 "$@" 2>/dev/null | head -n 1 | cut -c1-80; }
{ echo "order $(git rev-parse HEAD)"
  echo "cores $(nproc), $(v rustc --version), node $(v node --version), $(v "$CPP_FORMAT_BIN" --version)"
  echo "CI's qmllint: $(v "$QML_DELTA_CI_QMLLINT" --version)"; } > "$out"
# cloud-setup.sh installs the packages of CI's jobs that build and lint; check-cbom.sh asks for jq, which CI's runner has.
command -v jq > /dev/null || sh tools/ci/apt-install.sh install -y -q --no-install-recommends jq > "$q/jq.log" 2>&1 || echo "no jq: $(tail -n 1 "$q/jq.log")" >> "$out"
# The other qmllint, for property-override, which CI's version doesn't report (order/bin/qml-delta gives it on).
QC_QMLLINT_NEW=${QC_QMLLINT_NEW:-}
if [ -z "$QC_QMLLINT_NEW" ]; then
  python3 -m venv "$q/qt611" > "$q/pip.log" 2>&1 && "$q/qt611/bin/pip" install -q --no-cache-dir --no-deps --require-hashes -r order/qt611.txt >> "$q/pip.log" 2>&1
  for f in "$q"/qt611/lib/python3*/site-packages/PySide6/qmllint; do [ -x "$f" ] && "$f" --version > /dev/null 2>&1 && QC_QMLLINT_NEW=$f; done
fi
if [ -n "$QC_QMLLINT_NEW" ]; then echo "the newer qmllint: $(v "$QC_QMLLINT_NEW" --version)" >> "$out"
else echo "6.11 NOT RUN: $(tail -n 1 "$q/pip.log" | cut -c1-200)" >> "$out"; fi
export QC_QMLLINT_NEW

head_block() { # number, commit, merge base, round
  local n=$1 sha=$2 base=$3 t="$q/$4-$1" b="$q/block-$4-$1" t0=$SECONDS rc=2 l why="" qml=""
  l=$t.out; : > "$l"; rm -f "$t.times"
  if ! { git init -q "$t" && echo "$common/objects" > "$t/.git/objects/info/alternates" && git -C "$t" checkout -q --detach "$sha"; } >> "$l" 2>&1; then
    why="no checkout: $(tail -n 1 "$l" | cut -c1-160)"
  elif [ "$(git -C "$t" rev-parse HEAD)" != "$sha" ] || [ "$(git -C "$t" merge-base "$base" HEAD)" != "$base" ]; then why="not the commit or merge base ordered"
  else
    cd "$t" || return
    # (the files qml-delta judges: not the QML tests)
    qml=$(git diff --name-only "$base...HEAD" -- '*.qml' | grep -vE '/tests/|(^|/)tst_[^/]*$' | head -n 1)
    # What the checks take from the network, before the proxy goes (the tests ask servers on 127.0.0.1).
    [ ! -f tools/lint/package-lock.json ] || npm ci --prefix tools/lint --ignore-scripts --no-audit --no-fund > "$t.npm" 2>&1
    [ -z "$(git diff --name-only "$base...HEAD" -- Cargo.toml '*/Cargo.toml' Cargo.lock '*/Cargo.lock')" ] || cargo fetch --locked --manifest-path fuzz/Cargo.toml > "$t.fetch" 2>&1
    export QC_DELTA_SAYS="$t.delta"
    env -u HTTPS_PROXY -u https_proxy -u HTTP_PROXY -u http_proxy -u ALL_PROXY -u all_proxy QUICK_TIMES="$t.times" bash "$bin/quick-check" "$base" . > "$l" 2>&1
    rc=$?; cd "$src" || return
  fi
  { echo "== $(date -u +%T) commit $n: $sha on $base"
    if [ -n "$why" ]; then echo "NOT RUN $sha: $why"
    elif [ $rc = 0 ] && ! grep -qx "quick-check: all passed (${sha:0:9})" "$l"; then echo "NOT RUN $sha: quick-check didn't say it passed"
    elif [ $rc = 0 ] && [ -n "$qml" ] && ! { grep -q '^ok       qml-delta' "$l" && grep -q 'judged with CI.s version' "$t.delta"; }; then echo "NOT RUN $sha: its QML wasn't judged"
    elif [ $rc = 0 ] && [ -n "$qml" ] && [ -z "$QC_QMLLINT_NEW" ]; then echo "NOT RUN $sha: 6.11 NOT RUN (property-override); everything else passed"
    elif [ $rc = 0 ]; then echo "PASS $sha"
    elif [ $rc = 1 ]; then echo "RED $sha: $(sed -n 's/^RED  *\([^ :]*\).*/\1/p' "$l" | paste -sd ' ')"
    else echo "NOT RUN $sha: $(grep -E '^NOT RUN|^quick-check:' "$l" | head -n 2 | cut -c1-200 | paste -sd ' ')"; fi
    echo "seconds $((SECONDS - t0)); by step: $(paste -sd ',' "$t.times" 2>/dev/null)"
    sed 's/^/  /' "$l" | cut -c1-600
    [ ! -s "$t.delta" ] || sed 's/^/  what it said: /' "$t.delta" | cut -c1-400
    # A red check's own last lines.
    logs=$(sed -n 's/^quick-check: .*; logs in //p' "$l")
    [ $rc = 0 ] || [ ! -d "$logs" ] || for s in $(sed -n -E 's/^(RED|NOT RUN) +([^ :]*).*/\2/p' "$l"); do echo "  -- $s"
      # (node's failed tests stand anywhere among the 900: each with its first lines)
      { [ "$s" != node ] || grep -E -A 14 '^ *not ok ' "$logs/$s" | head -n 60; tail -n 40 "$logs/$s"; } 2>/dev/null | cut -c1-300 | sed 's/^/  | /'; done
  } > "$b"
  rm -rf -- "$t"; }
export -f head_block; export src q bin common
t0=$SECONDS
cat -n order/heads.txt | xargs -P "$at_once" -L1 bash -c 'head_block "$1" "$2" "$3" a' _
for n in $(seq 1 "$(grep -c . order/heads.txt)"); do cat "$q/block-a-$n" 2>/dev/null || echo "== commit $n: no result"; done >> "$out"
echo "== $(date -u +%T) all commits, $at_once at once: $((SECONDS - t0)) s" >> "$out"
if [ -e order/measure ]; then # (only to measure: the same again, two and four at once; a verdict that differs is written down)
  for k in 2 4; do
    [ "$(grep -c . order/heads.txt)" -ge $k ] || continue
    t0=$SECONDS; cat -n order/heads.txt | xargs -P "$k" -L1 bash -c 'head_block "$1" "$2" "$3" '"m$k" _
    echo "measured: $k at once: $((SECONDS - t0)) s; $(cat "$q"/block-m$k-* | grep -E '^seconds' | cut -d';' -f1 | paste -sd ' ')" >> "$out"
    for n in $(seq 1 "$(grep -c . order/heads.txt)"); do
      [ "$(sed -n 2p "$q/block-a-$n")" = "$(sed -n 2p "$q/block-m$k-$n")" ] || echo "differs with $k at once, commit $n: $(sed -n 2p "$q/block-m$k-$n")" >> "$out"; done
  done
fi
echo end >> "$out"
