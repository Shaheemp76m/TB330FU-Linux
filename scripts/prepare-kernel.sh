#!/usr/bin/env bash
set -euo pipefail

# Prepare a Kbuild output directory (build/kernel-6.6.118) using kernel/stock.config
# and Android Clang r510928, without modifying or flashing the tablet.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="$ROOT_DIR/upstream/kernel-common"
KOUT="$ROOT_DIR/build/kernel-6.6.118"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"
CFG="$ROOT_DIR/kernel/stock.config"
PATCH="$ROOT_DIR/kernel/patches/libbpf-const-correctness.patch"
TARGET_RELEASE="6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k"

[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing $CLANG_BIN/clang (run scripts/fetch-clang.sh)" >&2; exit 1; }
[ -f "$KSRC/Makefile" ] || { echo "ERROR: missing $KSRC (run scripts/fetch-kernel.sh)" >&2; exit 1; }
[ -f "$CFG" ] || { echo "ERROR: missing $CFG" >&2; exit 1; }

if git -C "$KSRC" apply --check "$PATCH" 2>/dev/null; then
  echo "Applying libbpf const-correctness patch..."
  git -C "$KSRC" apply "$PATCH"
fi

mkdir -p "$KOUT"
cp "$CFG" "$KOUT/.config"

# Embed exact target release suffix so vermagic matches without patching .ko files.
python3 - "$KOUT/.config" "$TARGET_RELEASE" <<'PY'
import sys
p, rel = sys.argv[1], sys.argv[2]
with open(p, "r") as f:
    s = f.read()
suffix = rel.split("6.6.118", 1)[1]
s = s.replace('CONFIG_LOCALVERSION="-4k"', f'CONFIG_LOCALVERSION="{suffix}"')
s = s.replace("CONFIG_LOCALVERSION_AUTO=y", "# CONFIG_LOCALVERSION_AUTO is not set")
with open(p, "w") as f:
    f.write(s)
PY

export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""

make -C "$KSRC" O="$KOUT" olddefconfig
make -C "$KSRC" O="$KOUT" prepare
ACTUAL_REL="$(make -s -C "$KSRC" O="$KOUT" kernelrelease)"
echo "Prepared kernelrelease: $ACTUAL_REL"
if [ "$ACTUAL_REL" != "$TARGET_RELEASE" ]; then
  echo "ERROR: Expected kernelrelease '$TARGET_RELEASE', got '$ACTUAL_REL'" >&2
  exit 1
fi

make -C "$KSRC" O="$KOUT" -j2 modules_prepare
echo "Kernel tree prepared successfully at $KOUT"
