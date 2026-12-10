#!/usr/bin/env bash
set -euo pipefail

# Fetch official Ubuntu 24.04.5 ARM64 base tarball, verify SHA-256,
# stage into build/rootfs/, install TB330FU overlay + systemd units + tb330fu-devd,
# and validate ARM64 user-mode execution via qemu-aarch64.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DL_DIR="$ROOT_DIR/build/downloads"
ROOTFS_DIR="$ROOT_DIR/build/rootfs"
TARBALL="ubuntu-base-24.04.5-base-arm64.tar.gz"
URL="https://cdimage.ubuntu.com/ubuntu-base/releases/24.04/release/$TARBALL"
EXPECTED_SHA256="a91d5a93010193712d346d761372b7c9db6dfcf093893161c64ca107f05914f2"

for cmd in curl tar sha256sum qemu-aarch64 sh; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

[ -x "$ROOT_DIR/build/userspace/tb330fu-devd" ] || {
  echo "ERROR: missing build/userspace/tb330fu-devd" >&2
  exit 1
}

mkdir -p "$DL_DIR"
if [ ! -f "$DL_DIR/$TARBALL" ]; then
  echo "Downloading $TARBALL..."
  curl --fail --location --retry 2 --connect-timeout 15 --max-time 300 -o "$DL_DIR/$TARBALL.part" "$URL"
  mv "$DL_DIR/$TARBALL.part" "$DL_DIR/$TARBALL"
fi

ACTUAL_SHA256="$(sha256sum "$DL_DIR/$TARBALL" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]; then
  echo "ERROR: SHA-256 mismatch! expected=$EXPECTED_SHA256 actual=$ACTUAL_SHA256" >&2
  exit 1
fi
echo "SHA256_MATCH: VERIFIED ($ACTUAL_SHA256)"

rm -rf "$ROOTFS_DIR"
mkdir -p "$ROOTFS_DIR"
tar -xzf "$DL_DIR/$TARBALL" -C "$ROOTFS_DIR" --exclude='./dev/*'

# Install overlay, systemd units, and tb330fu-devd
cp -a "$ROOT_DIR/rootfs/overlay/"* "$ROOTFS_DIR/"
install -d "$ROOTFS_DIR/usr/local/sbin" "$ROOTFS_DIR/etc/systemd/system" "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants"
install -m 0755 "$ROOT_DIR/build/userspace/tb330fu-devd" "$ROOTFS_DIR/usr/local/sbin/tb330fu-devd"
install -m 0644 "$ROOT_DIR/systemd/"*.service "$ROOTFS_DIR/etc/systemd/system/"

for svc in tb330fu-devd.service tb330fu-zram.service tb330fu-usb-ncm.service; do
  ln -sf "/etc/systemd/system/$svc" "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/$svc"
done

# Validate shell scripts & QEMU AArch64 execution inside staged rootfs
sh -n "$ROOTFS_DIR/usr/libexec/tb330fu-zram"
sh -n "$ROOTFS_DIR/usr/libexec/tb330fu-usb-ncm"
file "$ROOTFS_DIR/bin/dash"
qemu-aarch64 -L "$ROOTFS_DIR" "$ROOTFS_DIR/usr/bin/ls" -l "$ROOTFS_DIR/etc/systemd/system/tb330fu-"*.service
qemu-aarch64 -L "$ROOTFS_DIR" "$ROOTFS_DIR/usr/local/sbin/tb330fu-devd" 2>&1 || true
echo "ROOTFS_BASE_VALIDATION: VERIFIED"
