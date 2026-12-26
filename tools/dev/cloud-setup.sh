#!/bin/sh
# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
# Builds and tests the desktop part in a cloud container that has docker but
# isn't CI's Ubuntu 26.04: a container of CI's own image (ubuntu:26.04) with
# the packages ci.yml's jobs install, kept between runs.
#
#   sh tools/dev/cloud-setup.sh                  set up (again: only starts it)
#   sh tools/dev/cloud-setup.sh run <command>    run in it, in this checkout
#   e.g. ... run sh tools/ci/qml-tests.sh desktop/tests/tst_app_rail_badge.qml
#
# As root (it starts dockerd when none runs). Tested on Ubuntu 24.04 with 4
# cores (a Claude Code cloud session, 2026-12-26): 2.5 minutes from nothing,
# under a second again.
set -eu
src=$(cd "$(dirname "$0")/../.." && pwd)
name=ost-ubuntu-26.04

if ! docker info > /dev/null 2>&1; then
  setsid dockerd > /var/log/ost-dockerd.log 2>&1 < /dev/null &
  n=0
  until docker info > /dev/null 2>&1; do
    n=$((n + 1))
    [ "$n" -lt 60 ] || { echo "cloud-setup: dockerd didn't start:" >&2; tail -n 20 /var/log/ost-dockerd.log >&2; exit 1; }
    sleep 1
  done
fi

# The host's network, and the session's proxy settings and CA bundle
# (/root/.ccr) as they are now: a cloud session's proxy is on 127.0.0.1.
enter() {
  docker exec -w "$src" -e QMAKE=/usr/lib/qt6/bin/qmake6 -e CARGO_INCREMENTAL=0 \
    -e CARGO_PROFILE_DEV_DEBUG=0 -e CARGO_PROFILE_TEST_DEBUG=0 \
    -e HTTPS_PROXY -e NO_PROXY -e CARGO_HTTP_CAINFO -e SSL_CERT_FILE -e NODE_EXTRA_CA_CERTS \
    -e PIP_CERT -e GIT_SSL_CAINFO "$name" "$@"
}

if ! docker inspect "$name" > /dev/null 2>&1; then
  mkdir -p /root/.ccr
  docker create --name "$name" --init --network host -v "$src:$src" -v /root/.ccr:/root/.ccr:ro \
    ubuntu:26.04 sleep infinity > /dev/null
fi
docker start "$name" > /dev/null

if [ "${1:-}" = run ]; then
  shift
  enter test -f /.ost-ready || { echo "cloud-setup: not set up yet: sh $0" >&2; exit 1; }
  enter "$@"
  exit
fi
if ! enter test -f /.ost-ready; then
  # ci.yml's packages: the build's (debian/control), the app's own (its
  # ost-desktop Depends), then the Lint, Clippy, Format and JavaScript jobs'.
  enter sh desktop/packaging/build-deb.sh --deps-only
  run=$(sed -n '/^Package: ost-desktop$/,/^Description:/p' "$src/desktop/packaging/debian/control" \
    | sed -n '/^Depends:/,/^[A-Z][A-Za-z-]*:/p' | sed '1s/^Depends://; $d' \
    | tr ',' '\n' | sed 's/(.*)//; s/|.*//; s/[[:space:]]//g' | grep -v '^[$]{' | grep .)
  # shellcheck disable=SC2086  # one package per word
  enter sh tools/ci/apt-install.sh install -y -q --no-install-recommends $run \
    qml6-module-qttest clang-format clang-tidy shellcheck nodejs npm python3-venv python3-pil \
    rust-clippy rustfmt ccache cpio curl desktop-file-utils python3-gi gir1.2-glib-2.0
  enter git config --system --add safe.directory "$src"
  enter touch /.ost-ready
fi
echo "cloud-setup: $name is ready ($(enter /usr/lib/qt6/bin/qmllint --version))"
