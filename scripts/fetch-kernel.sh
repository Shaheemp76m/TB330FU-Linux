#!/usr/bin/env bash
set -euo pipefail

# Fetch Android kernel/common at the exact commit matching the tablet's 6.6.118-android15-8 kernel.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC_DIR="$ROOT_DIR/upstream/kernel-common"
KERNEL_COMMIT="f9c84f40b6ba6152b6f51daba0193c9564af4172"
KERNEL_URL="https://android.googlesource.com/kernel/common"

mkdir -p "$KSRC_DIR"
[ -d "$KSRC_DIR/.git" ] || git init -q "$KSRC_DIR"

if [ "$(git -C "$KSRC_DIR" rev-parse HEAD 2>/dev/null || true)" != "$KERNEL_COMMIT" ]; then
  echo "Fetching kernel/common @ $KERNEL_COMMIT (shallow)..."
  git -C "$KSRC_DIR" fetch --depth=1 "$KERNEL_URL" "$KERNEL_COMMIT"
  git -C "$KSRC_DIR" checkout -q --detach FETCH_HEAD
fi

ACTUAL_COMMIT="$(git -C "$KSRC_DIR" rev-parse HEAD)"
if [ "$ACTUAL_COMMIT" != "$KERNEL_COMMIT" ]; then
  echo "ERROR: Expected $KERNEL_COMMIT, got $ACTUAL_COMMIT" >&2
  exit 1
fi

echo "kernel/common ready at $KSRC_DIR ($ACTUAL_COMMIT)"
