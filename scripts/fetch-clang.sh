#!/usr/bin/env bash
set -euo pipefail

# Fetch Android Clang r510928 (LLVM 18.0.0) into toolchains/clang-r510928/ (gitignored).
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TOOLCHAIN_DIR="$ROOT_DIR/toolchains"
CLANG_DIR="$TOOLCHAIN_DIR/clang-r510928"
TGZ="$TOOLCHAIN_DIR/clang-r510928.tar.gz"
URL="https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/android15-release/clang-r510928.tar.gz"

mkdir -p "$TOOLCHAIN_DIR"

if [ ! -x "$CLANG_DIR/bin/clang" ]; then
  echo "Downloading Android Clang r510928..."
  curl --fail --location --retry 2 --retry-all-errors --connect-timeout 15 --max-time 900 -o "$TGZ.part" "$URL"
  mv "$TGZ.part" "$TGZ"
  mkdir -p "$CLANG_DIR"
  echo "Extracting to $CLANG_DIR..."
  tar -xf "$TGZ" -C "$CLANG_DIR"
  rm -f "$TGZ"
fi

"$CLANG_DIR/bin/clang" --version | head -n 2
