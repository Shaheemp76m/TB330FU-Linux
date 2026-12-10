#!/usr/bin/env bash
set -euo pipefail

# Build a static AArch64 BusyBox (1_36_stable) for vendor_boot stage1.
# Output: build/boot/busybox
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/upstream/busybox"
BUILD_DIR="$ROOT_DIR/build/busybox"
OUT_BIN="$ROOT_DIR/build/boot/busybox"
BUSYBOX_BRANCH="1_36_stable"
BUSYBOX_URL="https://github.com/mirror/busybox.git"

for cmd in git make aarch64-linux-gnu-gcc qemu-aarch64 file sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

mkdir -p "$ROOT_DIR/upstream" "$BUILD_DIR" "$ROOT_DIR/build/boot"

if [ ! -d "$SRC_DIR/.git" ]; then
  echo "Cloning BusyBox ($BUSYBOX_BRANCH)..."
  git clone --depth=1 --branch "$BUSYBOX_BRANCH" "$BUSYBOX_URL" "$SRC_DIR"
fi

echo "BusyBox commit: $(git -C "$SRC_DIR" rev-parse HEAD)"

make -C "$SRC_DIR" O="$BUILD_DIR" defconfig
sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' "$BUILD_DIR/.config"
# Disable tc (newer Linux UAPI headers dropped CBQ); not needed in stage1.
sed -i 's/CONFIG_TC=y/# CONFIG_TC is not set/' "$BUILD_DIR/.config"

make -C "$SRC_DIR" O="$BUILD_DIR" -j2 CROSS_COMPILE=aarch64-linux-gnu- ARCH=arm64 busybox

cp "$BUILD_DIR/busybox" "$OUT_BIN"
chmod 755 "$OUT_BIN"

file "$OUT_BIN"
APPLETS="$(qemu-aarch64 "$OUT_BIN" --list)"
for applet in sh insmod mount umount mknod mkdir chmod rm cat sleep tr basename dirname readlink switch_root; do
  echo "$APPLETS" | grep -qx "$applet" || {
    echo "ERROR: required BusyBox applet missing: $applet" >&2
    exit 1
  }
done

echo "All required stage1 BusyBox applets verified via qemu-aarch64."
sha256sum "$OUT_BIN"
