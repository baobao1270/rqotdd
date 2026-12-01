#!/bin/bash
ARCH_TARGET="$1"

if [ "$(uname)" != "Linux" ]; then
    echo "Not run musl build for non-Linux system (required: Linux, actual: $(uname))" >&2
    exit 0
fi

if [ -z "$ARCH_TARGET" ]; then
    echo "No target architecture specified"
    echo "Usage: $0 <arch>"
    exit 1
fi

export PROJECT_ROOT="$(pwd)"
export PROJECT_NAME="rqotdd"
export PROJECT_DIST="$PROJECT_ROOT/dist/linux-musl-$ARCH_TARGET"
export PROJECT_TOOLCHAINS="$PROJECT_ROOT/toolchains"

export RUST_TARGET="$ARCH_TARGET-unknown-linux-musl"
export RUST_TARGET_TRIPLE=$(echo "$RUST_TARGET" | tr "[:lower:]" "[:upper:]" | tr "-" "_")
export RUST_OUTPUT_BINARY="$PROJECT_ROOT/target/$RUST_TARGET/release/$PROJECT_NAME"

export MUSL_TARGET="$ARCH_TARGET-linux-musl"
export MUSL_TARGET_CROSS="$MUSL_TARGET-cross"
MUSL_RELEASE_URL="https://github.com/musl-cc/musl.cc/releases/download/v0.0.1"
MUSL_CHECKSUMS_SHA256="c370f03910051e694e08a8442242cbedb68d57b6d010c9c35eee9c2ffa8f8b3d"
MUSL_ARCHIVE="$MUSL_TARGET_CROSS.tgz"
export MUSL_TOOLCHAIN_URL="$MUSL_RELEASE_URL/$MUSL_ARCHIVE"
export MUSL_TOOLCHAIN_DIR="$PROJECT_TOOLCHAINS/$MUSL_TARGET_CROSS"
export MUSL_TOOLCHAIN_BIN="$MUSL_TOOLCHAIN_DIR/bin"
export MUSL_TOOLCHAIN_STRIP="$MUSL_TOOLCHAIN_BIN/$MUSL_TARGET-strip"

export CC="$MUSL_TOOLCHAIN_BIN/$MUSL_TARGET-cc"
export CARGO_TARGET_${RUST_TARGET_TRIPLE}_LINKER="$CC"

if [ ! -f "$PROJECT_ROOT/Cargo.toml" ] || [ ! -f "$PROJECT_ROOT/scripts/musl-cross-build.sh" ]; then
    echo "Please run this script at project root (the directory containing Cargo.toml)" >&2
    exit 1
fi

echo "======== musl-cross-build.sh ========"
env | grep --color PROJECT
env | grep --color TARGET
env | grep --color CARGO
env | grep --color RUST
env | grep --color MUSL
env | grep --color CC
echo "====================================="

if [ -d "$MUSL_TOOLCHAIN_DIR" ]; then
    echo "Toolchain '$MUSL_TARGET_CROSS' exists. Skipping download."
else
    echo "Toolchain '$MUSL_TARGET_CROSS' does not exist."
    mkdir -p "$PROJECT_TOOLCHAINS" || exit 1
    download_dir=$(mktemp -d "$PROJECT_TOOLCHAINS/.download.XXXXXX") || exit 1
    trap 'rm -rf -- "$download_dir"' EXIT

    checksums="$download_dir/SHA512SUMS"
    if ! curl -fsSL "$MUSL_RELEASE_URL/SHA512SUMS" -o "$checksums"; then
        echo "Failed to download musl toolchain checksums." >&2
        exit 1
    fi
    if ! printf '%s  %s\n' "$MUSL_CHECKSUMS_SHA256" "$checksums" | sha256sum -c - >/dev/null; then
        echo "Invalid musl toolchain checksum file." >&2
        exit 1
    fi

    checksum=$(awk -v archive="$MUSL_ARCHIVE" '$2 == archive { print $1; exit }' "$checksums")
    if [ -z "$checksum" ]; then
        echo "Checksum not found for '$MUSL_ARCHIVE'." >&2
        exit 1
    fi

    archive="$download_dir/$MUSL_ARCHIVE"
    echo "Download: $MUSL_TOOLCHAIN_URL"
    if ! curl -fsSL "$MUSL_TOOLCHAIN_URL" -o "$archive"; then
        echo "Failed: $MUSL_TOOLCHAIN_URL" >&2
        exit 1
    fi
    if ! printf '%s  %s\n' "$checksum" "$archive" | sha512sum -c - >/dev/null; then
        echo "Invalid checksum for '$MUSL_ARCHIVE'." >&2
        exit 1
    fi
    if ! tar -xvf "$archive" -C "$download_dir"; then
        echo "Failed to extract: $MUSL_TARGET_CROSS" >&2
        exit 1
    fi
    mv "$download_dir/$MUSL_TARGET_CROSS" "$MUSL_TOOLCHAIN_DIR" || exit 1
fi

rustup target add               "$RUST_TARGET"
cargo  build --release --target "$RUST_TARGET"
mkdir  -p "$PROJECT_DIST"
cp     -v "$RUST_OUTPUT_BINARY" "$PROJECT_DIST/$PROJECT_NAME"
$MUSL_TOOLCHAIN_STRIP           "$PROJECT_DIST/$PROJECT_NAME"
