#!/usr/bin/env bash
set -euo pipefail

# Launch an interactive QEMU ARM64 terminal-only OS session for TB330FU-Linux.
# Logs in at 'tb330fu login:' (users: 'tb330fu' or 'root', empty dev password).
# Press Ctrl-A then X (or run 'poweroff -f' as root) to exit QEMU.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
IMG="$ROOT_DIR/build/tests/terminal-rootfs.ext4"

[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-qemu-kernel.sh)" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD (run scripts/pack-stage1-ramdisk.sh)" >&2; exit 1; }

"$ROOT_DIR/scripts/build-terminal-rootfs.sh"

exec qemu-system-aarch64 \
  -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
  -kernel "$KIMG" -initrd "$INITRD" \
  -drive "file=$IMG,if=none,format=raw,id=hd0" \
  -device virtio-blk-device,drive=hd0 \
  -append "console=ttyAMA0 root=/dev/vda"
