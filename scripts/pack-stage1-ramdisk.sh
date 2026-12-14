#!/usr/bin/env bash
set -euo pipefail

# Package and validate the host-side stage1 ramdisk CPIO (newc + lz4).
# NOTE: Real hardware vendor_boot requires stock vendor_boot.img + 6.6.118 .ko modules.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
STAGE_DIR="$ROOT_DIR/build/boot/stage1-root"
OUT_CPIO="$ROOT_DIR/build/boot/stage1.cpio"
OUT_LZ4="$ROOT_DIR/build/boot/stage1.cpio.lz4"
INIT_BIN="$ROOT_DIR/build/boot/init"
BUSYBOX_BIN="$ROOT_DIR/build/boot/busybox"
STAGE1_SH="$ROOT_DIR/boot/stage1.sh"
EARLY_MODS_LIST="$ROOT_DIR/boot/modules.load.early"

for cmd in make cpio lz4 python3 sha256sum sh; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

make -C "$ROOT_DIR/boot" all
[ -x "$INIT_BIN" ] || { echo "ERROR: missing $INIT_BIN" >&2; exit 1; }
[ -x "$BUSYBOX_BIN" ] || { echo "ERROR: missing $BUSYBOX_BIN (run scripts/build-busybox.sh)" >&2; exit 1; }
[ -x "$STAGE1_SH" ] || { echo "ERROR: missing $STAGE1_SH" >&2; exit 1; }
[ -r "$EARLY_MODS_LIST" ] || { echo "ERROR: missing $EARLY_MODS_LIST" >&2; exit 1; }
sh -n "$STAGE1_SH"
if command -v qemu-aarch64 >/dev/null 2>&1; then
  qemu-aarch64 "$BUSYBOX_BIN" sh -n "$STAGE1_SH"
fi

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"/{bin,sbin,etc,proc,sys,dev,newroot,lib/modules,usr}
ln -sfn ../lib "$STAGE_DIR/usr/lib"

install -m 0755 "$INIT_BIN" "$STAGE_DIR/init"
install -m 0755 "$INIT_BIN" "$STAGE_DIR/tb330fu-init"
install -m 0755 "$BUSYBOX_BIN" "$STAGE_DIR/bin/busybox"
install -m 0755 "$STAGE1_SH" "$STAGE_DIR/etc/stage1.sh"
install -m 0644 "$EARLY_MODS_LIST" "$STAGE_DIR/lib/modules/modules.load.early"

# Include custom 6.6.118 early-boot helpers (display console, INT_POL fix & expdb kmsg logger)
for ko in \
  "$ROOT_DIR/kernel-modules/ovl/tb330fu_ovl.ko" \
  "$ROOT_DIR/kernel-modules/console/tb330fu_con.ko" \
  "$ROOT_DIR/kernel-modules/intpol/tb330fu_intpol.ko" \
  "$ROOT_DIR/kernel-modules/blklog/tb330fu_blklog.ko"
do
  if [ -f "$ko" ]; then
    install -m 0644 "$ko" "$STAGE_DIR/lib/modules/$(basename "$ko")"
  fi
done

# Include aarch64 e2fsck + resize2fs for pre-mount ext4 expansion on first boot
ARCH_ROOTFS="$ROOT_DIR/build/archarm-rootfs"
if [ -x "$ARCH_ROOTFS/usr/bin/resize2fs" ] && [ -x "$ARCH_ROOTFS/usr/bin/e2fsck" ]; then
  install -m 0755 "$ARCH_ROOTFS/usr/bin/resize2fs" "$STAGE_DIR/sbin/resize2fs"
  install -m 0755 "$ARCH_ROOTFS/usr/bin/e2fsck" "$STAGE_DIR/sbin/e2fsck"
  for lib in libe2p.so.2 libext2fs.so.2 libcom_err.so.2 libblkid.so.1 libuuid.so.1 libc.so.6 ld-linux-aarch64.so.1; do
    if [ -e "$ARCH_ROOTFS/usr/lib/$lib" ]; then
      install -m 0755 "$ARCH_ROOTFS/usr/lib/$lib" "$STAGE_DIR/lib/$lib"
    elif [ -e "$ARCH_ROOTFS/lib/$lib" ]; then
      install -m 0755 "$ARCH_ROOTFS/lib/$lib" "$STAGE_DIR/lib/$lib"
    else
      echo "ERROR: missing required shared library $lib for stage1 e2fsprogs" >&2
      exit 1
    fi
  done
else
  echo "WARNING: aarch64 e2fsck/resize2fs not found in $ARCH_ROOTFS; pre-mount resize disabled" >&2
fi

# Reproducible newc CPIO creation (fixed mtime, root/root ownership).
(
  cd "$STAGE_DIR"
  find . -print0 | LC_ALL=C sort -z | \
    cpio --null -o -H newc --reproducible --owner=0:0 > "$OUT_CPIO"
)

lz4 -l -9 -f "$OUT_CPIO" "$OUT_LZ4"

# Offline structural validation
echo "=== Validating CPIO contents ==="
CPIO_LIST="$(cpio -it < "$OUT_CPIO" 2>/dev/null)"
for req in "init" "tb330fu-init" "bin/busybox" "etc/stage1.sh" "lib/modules/modules.load.early" "proc" "sys" "dev" "newroot" "lib/modules"; do
  echo "$CPIO_LIST" | grep -qx "$req" || {
    echo "ERROR: missing required CPIO entry: $req" >&2
    exit 1
  }
done

echo "=== Artifacts ==="
ls -lh "$OUT_CPIO" "$OUT_LZ4"
sha256sum "$OUT_CPIO" "$OUT_LZ4"
echo "STAGE1_RAMDISK_VALIDATION: VERIFIED"
