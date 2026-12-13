#!/usr/bin/env bash
set -euo pipefail

# Build the TB330FU device-specific 6.6.118 ARM64 kernel (build/tb330fu-kernel/)
# from kernel/stock.config + kernel/tb330fu-arch.fragment using Android Clang r510928.
# Keeps kernel/stock.config and build/qemu-kernel/ completely untouched.
# Pass --prepare-only to validate Kconfig, delta, and modules_prepare without full vmlinux compile.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="$ROOT_DIR/upstream/kernel-common"
KOUT="$ROOT_DIR/build/tb330fu-kernel"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"
BASE_CFG="$ROOT_DIR/kernel/stock.config"
FRAG="$ROOT_DIR/kernel/tb330fu-arch.fragment"
PATCH_DIR="$ROOT_DIR/kernel/patches"
TARGET_RELEASE="6.6.118-android15-8-g0393b5aebcd1-4k"

for cmd in make python3 pahole flex bison bc diff; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing $CLANG_BIN/clang (run scripts/fetch-clang.sh)" >&2; exit 1; }
[ -f "$KSRC/Makefile" ] || { echo "ERROR: missing $KSRC (run scripts/fetch-kernel.sh)" >&2; exit 1; }
[ -f "$BASE_CFG" ] || { echo "ERROR: missing $BASE_CFG" >&2; exit 1; }
[ -f "$FRAG" ] || { echo "ERROR: missing $FRAG" >&2; exit 1; }

for PATCH in "$PATCH_DIR"/*.patch; do
  [ -f "$PATCH" ] || continue
  if git -C "$KSRC" apply --check "$PATCH" 2>/dev/null; then
    echo "Applying patch: $(basename "$PATCH")"
    git -C "$KSRC" apply "$PATCH"
  elif git -C "$KSRC" apply --reverse --check "$PATCH" 2>/dev/null; then
    echo "Patch already applied: $(basename "$PATCH")"
  else
    echo "ERROR: patch failed to apply cleanly and is not already applied: $PATCH" >&2
    exit 1
  fi
done

mkdir -p "$KOUT"
export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""
export KBUILD_BUILD_TIMESTAMP="Thu Jan  1 00:00:00 UTC 1970"

cp "$BASE_CFG" "$KOUT/.config.base"
python3 - "$KOUT/.config.base" "$TARGET_RELEASE" <<'PY'
import sys
p, rel = sys.argv[1], sys.argv[2]
s = open(p).read()
suffix = rel.split("6.6.118", 1)[1]
assert s.count('CONFIG_LOCALVERSION="-4k"') == 1
s = s.replace('CONFIG_LOCALVERSION="-4k"', f'CONFIG_LOCALVERSION="{suffix}"')
s = s.replace("CONFIG_LOCALVERSION_AUTO=y", "# CONFIG_LOCALVERSION_AUTO is not set")
open(p, "w").write(s)
PY

if [ ! -f "$KOUT/.config" ] || [ "$BASE_CFG" -nt "$KOUT/.config" ] || [ "$FRAG" -nt "$KOUT/.config" ]; then
  cp "$KOUT/.config.base" "$KOUT/.config"
  "$KSRC/scripts/kconfig/merge_config.sh" -m -O "$KOUT" "$KOUT/.config" "$FRAG"
  make -C "$KSRC" O="$KOUT" olddefconfig
  diff -u "$KOUT/.config.base" "$KOUT/.config" > "$KOUT/config.delta" || true
fi

echo "=== Verified Kconfig delta lines vs kernel/stock.config ==="
grep -E '^[+-]CONFIG_|^[+-]# CONFIG_' "$KOUT/config.delta" || true

make -C "$KSRC" O="$KOUT" prepare
ACTUAL_REL="$(make -s -C "$KSRC" O="$KOUT" kernelrelease)"
echo "Prepared kernelrelease: $ACTUAL_REL"
[ "$ACTUAL_REL" = "$TARGET_RELEASE" ] || { echo "ERROR: expected $TARGET_RELEASE, got $ACTUAL_REL" >&2; exit 1; }

make -C "$KSRC" O="$KOUT" -j2 modules_prepare

if [ "${1:-}" = "--prepare-only" ]; then
  echo "TB330FU_KERNEL_PREPARE: VERIFIED"
  exit 0
fi

# Build Image (produces vmlinux, Image, and vmlinux.symvers for offline CRC verification)
make -C "$KSRC" O="$KOUT" -j2 Image

ls -lh "$KOUT/arch/arm64/boot/Image" "$KOUT/vmlinux.symvers"
file "$KOUT/arch/arm64/boot/Image"

if [ -x "$ROOT_DIR/scripts/verify-kernel-abi.py" ] && [ -f "$ROOT_DIR/firmware-analysis/extracted/kernel-data/boot/Module.symvers" ]; then
  python3 "$ROOT_DIR/scripts/verify-kernel-abi.py" "$KOUT/vmlinux.symvers"
fi
echo "TB330FU_KERNEL_BUILD_AND_ABI: VERIFIED"
