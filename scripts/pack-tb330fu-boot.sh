#!/usr/bin/env bash
set -euo pipefail

# Host-only Android Boot Image v4 packager for TB330FU-Linux.
# Packages build/tb330fu-kernel/arch/arm64/boot/Image (gzip -9) into build/tb330fu-boot/boot.img
# matching the stock Android 15 Boot v4 layout (header_version=4, ramdisk=0, <= 32 MiB).
# NEVER touches firmware/ or the physical tablet.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/tb330fu-kernel/arch/arm64/boot/Image"
OUT_DIR="$ROOT_DIR/build/tb330fu-boot"
MAX_BOOT_BYTES=33554432

for cmd in gzip mkbootimg sha256sum stat; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-tb330fu-kernel.sh)" >&2; exit 1; }

mkdir -p "$OUT_DIR"
gzip -9 -n -c "$KIMG" > "$OUT_DIR/Image.gz"

mkbootimg \
  --header_version 4 \
  --kernel "$OUT_DIR/Image.gz" \
  --output "$OUT_DIR/boot.img"

BOOT_BYTES="$(stat -c '%s' "$OUT_DIR/boot.img")"
echo "Packed $OUT_DIR/boot.img ($BOOT_BYTES bytes, max $MAX_BOOT_BYTES bytes)"
[ "$BOOT_BYTES" -le "$MAX_BOOT_BYTES" ] || {
  echo "ERROR: boot.img exceeds 32 MiB boot partition ($BOOT_BYTES > $MAX_BOOT_BYTES)" >&2
  exit 1
}

(
  cd "$OUT_DIR"
  sha256sum Image.gz boot.img > checksums.sha256
)
cat "$OUT_DIR/checksums.sha256"
echo "TB330FU_BOOT_PACK: VERIFIED"
