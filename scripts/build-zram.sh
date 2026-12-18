#!/usr/bin/env bash
set -euo pipefail

# Build out-of-tree zsmalloc.ko and zram.ko against build/tb330fu-kernel/
# using Android Clang r510928 so vermagic and vmlinux.symvers CRCs match
# the running tablet kernel (6.6.118-android15-8-g0393b5aebcd1-4k).
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="$ROOT_DIR/upstream/kernel-common"
KOUT="$ROOT_DIR/build/tb330fu-kernel"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"
WORK_DIR="$ROOT_DIR/build/modules/zram"

[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing clang at $CLANG_BIN" >&2; exit 1; }
[ -f "$KOUT/vmlinux.symvers" ] || { echo "ERROR: missing $KOUT/vmlinux.symvers" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"

cp "$KSRC/mm/zsmalloc.c" "$WORK_DIR/"
cp "$KSRC"/drivers/block/zram/*.c "$KSRC"/drivers/block/zram/*.h "$WORK_DIR/"

cat > "$WORK_DIR/Makefile" <<'MK'
obj-m += zsmalloc.o zram.o
zram-y := zcomp.o zram_drv.o
ccflags-y += -I$(src) -UCONFIG_ZRAM_WRITEBACK -UCONFIG_ZRAM_MULTI_COMP
MK

export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""

make -C "$KOUT" M="$WORK_DIR" KBUILD_EXTRA_SYMBOLS="$KOUT/vmlinux.symvers" -j"$(nproc)" modules

for ko in zsmalloc.ko zram.ko; do
	[ -f "$WORK_DIR/$ko" ] || { echo "ERROR: failed to build $ko" >&2; exit 1; }
	echo "=== $ko ==="
	/sbin/modinfo "$WORK_DIR/$ko" | grep -E "^(filename|vermagic|depends|description):"
done
