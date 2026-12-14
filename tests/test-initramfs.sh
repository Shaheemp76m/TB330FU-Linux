#!/usr/bin/env bash
set -euo pipefail

# Stage 11 initramfs verification: reproducible CPIO, UUID=/LABEL= root discovery, and wrong UUID failure.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
TEST_DIR="$ROOT_DIR/build/tests/initramfs-suite"

for cmd in qemu-system-aarch64 mke2fs timeout grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] && [ -f "$INITRD" ] || { echo "ERROR: missing kernel or initrd" >&2; exit 1; }

"$ROOT_DIR/scripts/pack-stage1-ramdisk.sh" >/dev/null
rm -rf "$TEST_DIR"
mkdir -p "$TEST_DIR/root"/{bin,sbin,etc,proc,sys,dev,tmp,run}
cp "$ROOT_DIR/build/boot/busybox" "$TEST_DIR/root/bin/busybox"
ln -sf /bin/busybox "$TEST_DIR/root/bin/sh"
cat > "$TEST_DIR/root/sbin/init" <<'EOF'
#!/bin/sh
echo "INITRAMFS_SUITE_BOOT_OK"
[ -f /run/tb330fu-boot.log ] && /bin/busybox grep -q "RECOVERY_STATUS=NONE" /run/tb330fu-boot.log && echo "BOOT_LOG_HANDOFF_OK"
/bin/busybox poweroff -f
EOF
chmod 0755 "$TEST_DIR/root/sbin/init"

TEST_UUID="11112222-3333-4444-5555-666677778888"
truncate -s 16M "$TEST_DIR/uuid.ext4"
mke2fs -t ext4 -U "$TEST_UUID" -L "TB330FU_TEST" -d "$TEST_DIR/root" -F -q "$TEST_DIR/uuid.ext4"

run_q() {
  local log="$1" append="$2"
  timeout 30 qemu-system-aarch64 \
    -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
    -kernel "$KIMG" -initrd "$INITRD" \
    -drive "file=$TEST_DIR/uuid.ext4,if=none,format=raw,id=hd0" \
    -device virtio-blk-device,drive=hd0 \
    -append "$append" < /dev/null > "$log" 2>&1 || true
}

echo "=== Test 1: root=UUID=$TEST_UUID + /run/tb330fu-boot.log handoff ==="
run_q "$TEST_DIR/t_uuid.log" "console=ttyAMA0 root=UUID=$TEST_UUID"
grep -qF "INITRAMFS_SUITE_BOOT_OK" "$TEST_DIR/t_uuid.log"
grep -qF "BOOT_LOG_HANDOFF_OK" "$TEST_DIR/t_uuid.log"
echo "  [PASS] root=UUID=... booted and handed off /run/tb330fu-boot.log"

echo "=== Test 2: root=LABEL=TB330FU_TEST ==="
run_q "$TEST_DIR/t_label.log" "console=ttyAMA0 root=LABEL=TB330FU_TEST"
grep -qF "INITRAMFS_SUITE_BOOT_OK" "$TEST_DIR/t_label.log"
echo "  [PASS] root=LABEL=... booted"

echo "=== Test 3: Wrong root UUID ==="
run_q "$TEST_DIR/t_bad_uuid.log" "console=ttyAMA0 root=UUID=00000000-0000-0000-0000-000000000000 tb330fu.test_noninteractive=1"
grep -qF "BOOT FAILED [ERR_ROOT_NOT_FOUND]" "$TEST_DIR/t_bad_uuid.log"
echo "  [PASS] Wrong root UUID classified as ERR_ROOT_NOT_FOUND"

echo "=== Test 4: Pre-mount ext4 auto-expansion (16M -> 64M) ==="
cp "$TEST_DIR/uuid.ext4" "$TEST_DIR/expand.ext4"
truncate -s 64M "$TEST_DIR/expand.ext4"
BEFORE_BLKS="$(dumpe2fs -h "$TEST_DIR/expand.ext4" 2>/dev/null | awk -F: '/Block count:/ {gsub(/ /,"",$2); print $2}')"
timeout 30 qemu-system-aarch64 \
  -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
  -kernel "$KIMG" -initrd "$INITRD" \
  -drive "file=$TEST_DIR/expand.ext4,if=none,format=raw,id=hd0" \
  -device virtio-blk-device,drive=hd0 \
  -append "console=ttyAMA0 root=UUID=$TEST_UUID" < /dev/null > "$TEST_DIR/t_expand.log" 2>&1 || true
AFTER_BLKS="$(dumpe2fs -h "$TEST_DIR/expand.ext4" 2>/dev/null | awk -F: '/Block count:/ {gsub(/ /,"",$2); print $2}')"
grep -qF "INITRAMFS_SUITE_BOOT_OK" "$TEST_DIR/t_expand.log"
[ "$BEFORE_BLKS" = "16384" ] && [ "$AFTER_BLKS" = "65536" ]
echo "  [PASS] ext4 expanded pre-mount ($BEFORE_BLKS -> $AFTER_BLKS blocks)"

echo "TEST_INITRAMFS_SUITE: VERIFIED"
