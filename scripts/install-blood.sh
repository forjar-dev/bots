#!/bin/sh
# Install the Blood toolchain pinned in workspace.blood.
# Exits at once when it is already there. Otherwise runs the official installer
# with `--version <pin>` and fails unless the result reports exactly that version.
# Note: installing also makes that version the default under ~/.blood.
set -eu
cd "$(dirname "$0")/.."

INSTALL_URL="https://blood-lang.org/install.sh"
BLOOD="$HOME/.blood/bin/blood"

die() {
    echo "install-blood: $*" >&2
    exit 1
}

PIN=$(sed -n 's/^[[:space:]]*toolchain:[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' workspace.blood)
[ -n "$PIN" ] || die "no toolchain pin found in workspace.blood"

installed_version() {
    if [ -x "$BLOOD" ]; then
        "$BLOOD" --version 2>/dev/null | awk 'NR == 1 { print $2 }'
    fi
}

if [ "$(installed_version)" = "$PIN" ]; then
    echo "ok: blood $PIN already installed"
    exit 0
fi

command -v curl >/dev/null 2>&1 || die "curl is required to install blood $PIN"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

curl -fsSL --proto '=https' --tlsv1.2 --retry 3 -o "$TMP/install.sh" "$INSTALL_URL" ||
    die "cannot download $INSTALL_URL (install blood $PIN by hand)"
sh "$TMP/install.sh" --version "$PIN" --root "$HOME/.blood" ||
    die "the official installer could not install blood $PIN"

found=$(installed_version)
[ "$found" = "$PIN" ] || die "expected blood $PIN, found '${found:-none}'"
echo "ok: installed blood $PIN"
