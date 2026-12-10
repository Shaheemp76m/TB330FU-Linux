#!/usr/bin/env bash
set -euo pipefail

# Non-destructive check of the Arch Linux development host for TB330FU-Linux.

REQUIRED_CMDS=(
  git adb fastboot gcc dtc qemu-aarch64 qemu-system-aarch64
  mkbootimg python3 make cmake ninja meson curl wget bc
)
OPTIONAL_CMDS=(
  aarch64-linux-gnu-gcc clang pahole bpftool cpio lz4 zstd gh
)

missing_req=0
echo "=== Required host tools ==="
for cmd in "${REQUIRED_CMDS[@]}"; do
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "  [OK]      %-24s %s\n" "$cmd" "$(command -v "$cmd")"
  else
    printf "  [MISSING] %-24s\n" "$cmd"
    missing_req=1
  fi
done

echo ""
echo "=== Phase 2/3 cross-build & boot-image tools ==="
for cmd in "${OPTIONAL_CMDS[@]}"; do
  if command -v "$cmd" >/dev/null 2>&1; then
    printf "  [OK]      %-24s %s\n" "$cmd" "$(command -v "$cmd")"
  else
    printf "  [MISSING] %-24s\n" "$cmd"
  fi
done

echo ""
echo "=== Disk & Memory ==="
free -h | awk 'NR==1 || NR==2 {print "  " $0}'
df -h . | awk 'NR==1 || NR==2 {print "  " $0}'

exit "$missing_req"
