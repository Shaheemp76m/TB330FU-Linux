#!/usr/bin/env bash
set -euo pipefail

# Launch an interactive QEMU ARM64 terminal session for TB330FU-Linux.
# Type 'poweroff -f' or press Ctrl-A X to exit QEMU.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
BUSYBOX="$ROOT_DIR/build/boot/busybox"
WORK_DIR="$ROOT_DIR/build/tests/interactive-root"
IMG="$ROOT_DIR/build/tests/interactive.ext4"

[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-qemu-kernel.sh)" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD (run scripts/pack-stage1-ramdisk.sh)" >&2; exit 1; }
[ -x "$BUSYBOX" ] || { echo "ERROR: missing $BUSYBOX (run scripts/build-busybox.sh)" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"/{bin,sbin,etc,proc,sys,dev,tmp,root}
cp "$BUSYBOX" "$WORK_DIR/bin/busybox"
for cmd in sh ls cat cp mv rm mkdir rmdir mount umount ps top df free uname dmesg clear poweroff reboot; do
  ln -sf /bin/busybox "$WORK_DIR/bin/$cmd"
done

cat > "$WORK_DIR/sbin/init" <<'INITSH'
#!/bin/sh
export PATH=/bin:/sbin
export HOME=/root
export PS1='tb330fu:\w# '

echo ""
echo "========================================"
echo "TB330FU-Linux (Interactive QEMU Terminal)"
echo "Kernel: $(/bin/busybox uname -r) ($(/bin/busybox uname -m))"
echo "========================================"
echo "[ OK ] Initramfs started"
echo "[ OK ] Root filesystem mounted"
echo "[ OK ] Interactive shell ready (type 'poweroff -f' to exit)"
echo ""

cd /root
exec /bin/busybox sh -i < /dev/console > /dev/console 2>&1
INITSH
chmod 0755 "$WORK_DIR/sbin/init"

truncate -s 32M "$IMG"
mke2fs -t ext4 -d "$WORK_DIR" -F -q "$IMG"

exec qemu-system-aarch64 \
  -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
  -kernel "$KIMG" -initrd "$INITRD" \
  -drive "file=$IMG,if=none,format=raw,id=hd0" \
  -device virtio-blk-device,drive=hd0 \
  -append "console=ttyAMA0 root=/dev/vda"
