#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Stage display, tb330fu-tty, and tb330fu-kbd-server onto the running tablet's
# /dev/shm/tb330fu-persist for clean, reversible installation into /usr/local.
# Never touches boot_a, vendor_boot_a, vbmeta_a, USB-NCM, or SSH.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-tb330fu@192.168.7.2}"
KEY="${TB330FU_SSH_KEY:-$HOME/.ssh/id_ed25519_tb330fu}"

for f in \
  "$ROOT_DIR/build/stage25/tb330fu_fb.ko" \
  "$ROOT_DIR/build/stage25/simpledrm.ko" \
  "$ROOT_DIR/build/stage26/tb330fu-tty" \
  "$ROOT_DIR/build/stage26/tb330fu-kbd-server" \
  "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-display.service" \
  "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-tty.service"
do
  [ -f "$f" ] || { echo "ERROR: missing $f" >&2; exit 1; }
done

ssh -o BatchMode=yes -i "$KEY" "$TARGET" "mkdir -p /dev/shm/tb330fu-persist"
scp -o BatchMode=yes -i "$KEY" \
  "$ROOT_DIR/build/stage25/tb330fu_fb.ko" \
  "$ROOT_DIR/build/stage25/simpledrm.ko" \
  "$ROOT_DIR/build/stage26/tb330fu-tty" \
  "$ROOT_DIR/build/stage26/tb330fu-kbd-server" \
  "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-display.service" \
  "$ROOT_DIR/rootfs/overlay/etc/systemd/system/tb330fu-tty.service" \
  "$TARGET:/dev/shm/tb330fu-persist/"

echo "Staged files in $TARGET:/dev/shm/tb330fu-persist/"
