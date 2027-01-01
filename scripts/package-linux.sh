#!/bin/sh
# Package the headless Linux daemon (the desktop app is macOS-only).
#
#   ./scripts/package-linux.sh [--version X.Y.Z] [--target x86_64|aarch64]
#
# On Linux, for this host's architecture: builds the release daemon, smoke-tests it and
# writes out/release/forjar-botsd-<version>-linux-<arch>.tar.gz + SHA256SUMS.txt.
# Otherwise (macOS, or --target another architecture): builds out/forjar-botsd-linux with the Docker builder image if present
# (FORJAR_LINUX_BUILDER_IMAGE), otherwise only verifies Linux LLVM IR emission.
set -eu
cd "$(dirname "$0")/.."
export PATH="$HOME/.blood/bin:$PATH"

die() {
    echo "package-linux: $*" >&2
    exit 1
}
usage() {
    echo "usage: $0 [--version X.Y.Z] [--target x86_64|aarch64]"
}

FILE_VERSION=$(cat VERSION)
VERSION="$FILE_VERSION"
TARGET=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --version)
            [ "$#" -ge 2 ] || die "--version needs a value"
            VERSION="$2"
            shift 2
            ;;
        --version=*)
            VERSION="${1#--version=}"
            shift
            ;;
        --target)
            [ "$#" -ge 2 ] || die "--target needs a value"
            TARGET="$2"
            shift 2
            ;;
        --target=*)
            TARGET="${1#--target=}"
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
done

case "$VERSION" in
    *[!0-9.]*) die "version '$VERSION' is not X.Y.Z" ;;
esac
printf '%s\n' "$VERSION" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || die "version '$VERSION' is not X.Y.Z"
case "$TARGET" in
    "" | x86_64 | aarch64) ;;
    arm64) TARGET=aarch64 ;;
    *) die "unsupported target '$TARGET' (expected x86_64 or aarch64)" ;;
esac

TMP_DIR=$(mktemp -d)
cleanup() {
    rm -rf "${TMP_DIR:?}"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

case "$(uname -m)" in
    x86_64) HOST_ARCH=x86_64 RELEASE_ARCH=x86_64 ;;
    aarch64 | arm64) HOST_ARCH=aarch64 RELEASE_ARCH=arm64 ;;
    *) die "unsupported host architecture $(uname -m)" ;;
esac

package_native() {
    if [ "$VERSION" != "$FILE_VERSION" ]; then
        echo "package-linux: warning: the binary reports $FILE_VERSION (VERSION file), the archive says $VERSION" >&2
    fi

    mkdir -p out/release
    blood build --release daemon.main -o out/forjar-botsd
    ./scripts/smoke-daemon.sh out/forjar-botsd "$FILE_VERSION"
    # The desktop looks for this name when deploying a daemon to a Linux machine.
    cp out/forjar-botsd out/forjar-botsd-linux

    tarball="forjar-botsd-${VERSION}-linux-${RELEASE_ARCH}.tar.gz"
    rm -f out/release/*-linux-* out/release/SHA256SUMS.txt
    tar -czf "out/release/${tarball}" -C out forjar-botsd
    (cd out/release && sha256sum "$tarball" >SHA256SUMS.txt)
    echo "ok: out/release/${tarball}"
}

cross_from_host() {
    arch="${TARGET:-x86_64}"
    case "$arch" in
        x86_64) platform=linux/amd64 ;;
        *) platform=linux/arm64 ;;
    esac
    triple="${arch}-unknown-linux-gnu"
    pin=$(sed -n 's/^[[:space:]]*toolchain:[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' workspace.blood)
    image="${FORJAR_LINUX_BUILDER_IMAGE:-forjar-blood-linux:${pin}}"

    if command -v docker >/dev/null 2>&1 &&
        docker info >/dev/null 2>&1 &&
        docker image inspect "$image" >/dev/null 2>&1; then
        echo "==> building out/forjar-botsd-linux ($triple) with $image"
        mkdir -p out
        docker run --rm --platform "$platform" -v "$(pwd):/work" -w /work "$image" \
            blood build daemon.main -o out/forjar-botsd-linux --release
        ls -lh out/forjar-botsd-linux
        echo "ok: built out/forjar-botsd-linux ($triple)"
        return 0
    fi

    echo "==> Docker builder '$image' unavailable; verifying Linux LLVM IR emission only"
    for t in aarch64-unknown-linux-gnu x86_64-unknown-linux-gnu; do
        blood build daemon.main --emit ir --target "$t" -o "$TMP_DIR/$t"
        shards=$(find "$TMP_DIR/$t" -maxdepth 1 -name '*.ll' | wc -l | tr -d ' ')
        [ "$shards" -gt 0 ] || die "no LLVM IR shards emitted for $t"
        echo "ok: $t emitted $shards LLVM IR shards"
    done
    echo "note: no ELF was linked. Build on a Linux host, or provide the Docker image '$image'."
}

if [ "$(uname -s)" = Linux ] && { [ -z "$TARGET" ] || [ "$TARGET" = "$HOST_ARCH" ]; }; then
    package_native
else
    cross_from_host
fi
