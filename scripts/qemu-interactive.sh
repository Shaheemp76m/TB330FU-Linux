#!/usr/bin/env bash
set -euo pipefail

# Launch an interactive QEMU ARM64 Arch Linux ARM (systemd PID 1) session for TB330FU-Linux.
# Login at 'tb330fu login:' -> user: tb330fu / password: tb330fu (sudo enabled).
# SSH from host (once booted): ssh -p 22222 tb330fu@127.0.0.1
# Press Ctrl-A then X (or run 'sudo poweroff') to exit QEMU.
# Pass --fresh to reset the interactive disk image from build/archarm-rootfs.ext4.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
SRC_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
RUN_IMG="$ROOT_DIR/build/tests/archarm-interactive.ext4"

[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run ./scripts/build-qemu-kernel.sh)" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD (run ./scripts/pack-stage1-ramdisk.sh)" >&2; exit 1; }
if [ ! -f "$SRC_IMG" ]; then
  echo "Building Arch Linux ARM rootfs first..."
  "$ROOT_DIR/scripts/build-archarm-rootfs.sh"
fi

mkdir -p "$(dirname "$RUN_IMG")"
if [ "${1:-}" = "--fresh" ] || [ ! -f "$RUN_IMG" ]; then
  cp --sparse=always "$SRC_IMG" "$RUN_IMG"
fi

exec qemu-system-aarch64 \
  -M virt -cpu cortex-a53 -m 1G -nographic -no-reboot \
  -kernel "$KIMG" -initrd "$INITRD" \
  -drive "file=$RUN_IMG,if=none,format=raw,id=hd0" \
  -device virtio-blk-device,drive=hd0 \
  -netdev user,id=net0,hostfwd=tcp:127.0.0.1:22222-:22 \
  -device virtio-net-device,netdev=net0 \
  -append "console=ttyAMA0 root=/dev/vda rw"
