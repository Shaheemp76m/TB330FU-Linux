#!/usr/bin/env bash
set -euo pipefail

# Build out-of-tree panfrost.ko against build/kernel-6.6.118/ using Android Clang r510928.
# NOTE: Uses KBUILD_MODPOST_WARN=1 until stock 17.0.502 Module.symvers is extracted.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="$ROOT_DIR/upstream/kernel-common"
KOUT="$ROOT_DIR/build/kernel-6.6.118"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"
MOD_SRC="$ROOT_DIR/kernel/modules/panfrost"
WORK_DIR="$ROOT_DIR/build/modules/panfrost"

[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing clang" >&2; exit 1; }
[ -f "$KOUT/include/generated/utsrelease.h" ] || { echo "ERROR: run scripts/prepare-kernel.sh first" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"

cp "$KSRC"/drivers/gpu/drm/panfrost/*.c "$KSRC"/drivers/gpu/drm/panfrost/*.h "$WORK_DIR/"
cp "$KSRC"/drivers/gpu/drm/scheduler/*.c "$KSRC"/drivers/gpu/drm/scheduler/*.h "$WORK_DIR/"
cp "$MOD_SRC/noexport.h" "$MOD_SRC/tb330fu_gpu.c" "$MOD_SRC/tb330fu_gpu.h" "$MOD_SRC/tb330fu_drm_compat.c" "$WORK_DIR/"

python3 "$MOD_SRC/patch_panfrost.py" "$WORK_DIR"

cat > "$WORK_DIR/Makefile" <<'MK'
obj-m += panfrost.o
panfrost-y := panfrost_drv.o panfrost_device.o panfrost_devfreq.o panfrost_gem.o panfrost_gem_shrinker.o panfrost_gpu.o panfrost_job.o panfrost_mmu.o panfrost_perfcnt.o panfrost_dump.o sched_main.o sched_entity.o sched_fence.o tb330fu_gpu.o tb330fu_drm_compat.o
ccflags-y += -include $(src)/noexport.h -I$(src) -I$(srctree)/drivers/gpu/drm -Wno-unused-function
MK

export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""

make -C "$KOUT" M="$WORK_DIR" -j2 KBUILD_MODPOST_WARN=1 modules

file "$WORK_DIR/panfrost.ko"
ls -lh "$WORK_DIR/panfrost.ko"
sha256sum "$WORK_DIR/panfrost.ko"
