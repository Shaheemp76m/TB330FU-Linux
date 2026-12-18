#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KOUT="$ROOT_DIR/build/tb330fu-kernel"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"
SRC_DIR="$ROOT_DIR/kernel-modules/ppmtemp"
WORK_DIR="$ROOT_DIR/build/modules/ppmtemp"

[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing clang at $CLANG_BIN" >&2; exit 1; }
[ -f "$KOUT/vmlinux.symvers" ] || { echo "ERROR: missing $KOUT/vmlinux.symvers" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"
cp "$SRC_DIR/tb330fu_ppmtemp.c" "$SRC_DIR/Makefile" "$WORK_DIR/"

cat > "$WORK_DIR/ppm.symvers" <<'SYM'
0x9ffe28b8	mt_ppm_thermal_get_cpu_cluster_temp_cb	mtk_ppm_v3	EXPORT_SYMBOL	
SYM

export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""

make -C "$KOUT" M="$WORK_DIR" KBUILD_EXTRA_SYMBOLS="$KOUT/vmlinux.symvers $WORK_DIR/ppm.symvers" -j"$(nproc)" modules
/sbin/modinfo "$WORK_DIR/tb330fu_ppmtemp.ko" | grep -E "^(filename|vermagic|depends):"
