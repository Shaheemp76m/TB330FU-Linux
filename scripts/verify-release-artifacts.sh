#!/usr/bin/env bash
set -euo pipefail

# Host-only end-to-end verification of all TB330FU-Linux release artifacts.
# Never touches firmware/ or the physical tablet.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/tb330fu-kernel/arch/arm64/boot/Image"
KSYMVERS="$ROOT_DIR/build/tb330fu-kernel/vmlinux.symvers"
BOOT_IMG="$ROOT_DIR/build/tb330fu-boot/boot.img"
STAGE1_LZ4="$ROOT_DIR/build/boot/stage1.cpio.lz4"
VBOOT_GEN="$ROOT_DIR/firmware-analysis/generated/vendor_boot-tb330fu-linux.img"
VBOOT_REF="$ROOT_DIR/firmware-analysis/working-copies/vendor_boot.img"
ROOTFS_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
REL_DIR="$ROOT_DIR/build/release"

for f in "$KIMG" "$KSYMVERS" "$BOOT_IMG" "$STAGE1_LZ4" "$VBOOT_GEN" "$VBOOT_REF" "$ROOTFS_IMG"; do
  [ -f "$f" ] || { echo "ERROR: missing required artifact: $f" >&2; exit 1; }
done

echo "=== 1. Kernel ABI & Vendor Module CRC Closure (344 .ko modules) ==="
python3 "$ROOT_DIR/scripts/verify-kernel-abi.py" "$KSYMVERS" >/dev/null
echo "  [PASS] 0 broken/mismatched vendor module imports"

echo "=== 2. Android boot.img v4 Validation ==="
"$ROOT_DIR/tests/validate-tb330fu-boot.sh" >/dev/null
echo "  [PASS] boot.img v4 (<= 32 MiB, SHA-256 Image parity)"

echo "=== 3. Android vendor_boot.img v4 Validation ==="
"$ROOT_DIR/scripts/validate-vendor-boot-v4.sh" "$VBOOT_GEN" "$VBOOT_REF" init_boot >/dev/null
echo "  [PASS] vendor_boot v4 (<= 64 MiB, frag[0]+recovery+DTB preserved, frag[2]=stage1.cpio.lz4)"

echo "=== 4. Arch Linux ARM Rootfs ext4 Validation ==="
e2fsck -fn "$ROOTFS_IMG" >/dev/null
TUNE_INFO="$(tune2fs -l "$ROOTFS_IMG")"
echo "$TUNE_INFO" | grep -q "TB330FU_ROOT"
echo "$TUNE_INFO" | grep -q "7b330f01-a111-4000-8000-000000000001"
echo "  [PASS] ext4 clean, LABEL=TB330FU_ROOT, UUID=7b330f01-a111-4000-8000-000000000001"

echo "=== 5. Generating build/release/SHA256SUMS ==="
mkdir -p "$REL_DIR"
sha256sum "$KIMG" "$KSYMVERS" "$BOOT_IMG" "$STAGE1_LZ4" "$VBOOT_GEN" "$ROOTFS_IMG" > "$REL_DIR/SHA256SUMS"
cat "$REL_DIR/SHA256SUMS"
echo "TB330FU_RELEASE_ARTIFACTS: VERIFIED"
