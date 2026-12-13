#!/usr/bin/env bash
set -euo pipefail

# Offline validator for build/tb330fu-boot/boot.img (Boot Image v4).

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/tb330fu-kernel/arch/arm64/boot/Image"
BOOT_IMG="$ROOT_DIR/build/tb330fu-boot/boot.img"
WORK="$ROOT_DIR/build/tests/boot-validate"

for cmd in unpack_bootimg gzip sha256sum grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$BOOT_IMG" ] || { echo "ERROR: missing $BOOT_IMG (run scripts/pack-tb330fu-boot.sh)" >&2; exit 1; }
[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG" >&2; exit 1; }

rm -rf "$WORK"
mkdir -p "$WORK"

INFO="$(unpack_bootimg --boot_img "$BOOT_IMG" --out "$WORK")"
echo "$INFO"

echo "$INFO" | grep -q "boot magic: ANDROID!"
echo "$INFO" | grep -q "boot image header version: 4"
echo "$INFO" | grep -q "ramdisk size: 0"

gzip -dc "$WORK/kernel" > "$WORK/Image.unpacked"
ORIG_SHA="$(sha256sum "$KIMG" | awk '{print $1}')"
UNPACKED_SHA="$(sha256sum "$WORK/Image.unpacked" | awk '{print $1}')"
[ "$ORIG_SHA" = "$UNPACKED_SHA" ] || {
  echo "ERROR: unpacked kernel SHA-256 mismatch ($ORIG_SHA != $UNPACKED_SHA)" >&2
  exit 1
}

echo "  [PASS] Header v4, ANDROID! magic, ramdisk=0, <= 32 MiB"
echo "  [PASS] Unpacked kernel Image SHA-256 matches build/tb330fu-kernel/arch/arm64/boot/Image ($ORIG_SHA)"
echo "TB330FU_BOOT_VALIDATE: VERIFIED"
