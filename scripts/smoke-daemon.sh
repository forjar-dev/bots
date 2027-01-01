#!/bin/sh
# Smoke a built daemon on a throwaway home: --version, ping, shutdown.
#
#   ./scripts/smoke-daemon.sh <path-to-forjar-botsd> <expected-version>
set -eu

die() {
    echo "smoke-daemon: $*" >&2
    exit 1
}

[ "$#" -eq 2 ] || die "usage: $0 <path-to-forjar-botsd> <expected-version>"
BINARY="$1"
EXPECTED_VERSION="$2"

TMP_DIR=$(mktemp -d)
DAEMON_PID=""
cleanup() {
    if [ -n "$DAEMON_PID" ] && kill -0 "$DAEMON_PID" 2>/dev/null; then
        kill -TERM "$DAEMON_PID" 2>/dev/null || true
        wait "$DAEMON_PID" 2>/dev/null || true
    fi
    rm -rf "${TMP_DIR:?}"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

"$BINARY" --version | grep -q "^forjar-botsd ${EXPECTED_VERSION} " || die "unexpected --version output"
"$BINARY" serve --home "$TMP_DIR" --sock "$TMP_DIR/d.sock" &
DAEMON_PID=$!
i=0
while [ ! -S "$TMP_DIR/d.sock" ]; do
    i=$((i + 1))
    [ "$i" -lt 500 ] || die "daemon socket did not appear"
    kill -0 "$DAEMON_PID" 2>/dev/null || die "daemon exited before listening"
    sleep 0.02
done
"$BINARY" ping --sock "$TMP_DIR/d.sock" | grep -q '"ok":true' || die "ping failed"
"$BINARY" shutdown --sock "$TMP_DIR/d.sock" >/dev/null
wait "$DAEMON_PID"
DAEMON_PID=""
echo "ok: daemon smoke (version, ping, shutdown) on $BINARY"
