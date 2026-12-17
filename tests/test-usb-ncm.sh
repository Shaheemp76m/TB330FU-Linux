#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Host-side verification suite for TB330FU USB-NCM networking & SSH configuration.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== Test 1: Shell syntax checks ==="
sh -n "$ROOT_DIR/rootfs/overlay/usr/libexec/tb330fu-usb-ncm"
bash -n "$ROOT_DIR/scripts/setup-host-usb-ncm.sh"
bash -n "$ROOT_DIR/scripts/diag-usb-ncm.sh"
bash -n "$ROOT_DIR/scripts/build-archarm-rootfs.sh"
echo "  [PASS] All USB-NCM & rootfs scripts pass syntax checks"

echo "=== Test 2: Tablet systemd-networkd & SSH configuration checks ==="
NET_FILE="$ROOT_DIR/rootfs/overlay/etc/systemd/network/10-usb-ncm.network"
grep -qx 'Name=usb\*' "$NET_FILE"
grep -qx 'Address=192.168.7.2/24' "$NET_FILE"
grep -qx 'ConfigureWithoutCarrier=yes' "$NET_FILE"
grep -qx 'IgnoreCarrierLoss=yes' "$NET_FILE"

SSHD_CONF="$ROOT_DIR/rootfs/overlay/etc/ssh/sshd_config.d/10-tb330fu.conf"
grep -qx 'ListenAddress 192.168.7.2' "$SSHD_CONF"
grep -qx 'PermitRootLogin no' "$SSHD_CONF"
grep -qx 'PubkeyAuthentication yes' "$SSHD_CONF"

SSHD_UNIT="$ROOT_DIR/rootfs/overlay/etc/systemd/system/sshd.service.d/10-usb-ncm.conf"
grep -q 'tb330fu-usb-ncm.service' "$SSHD_UNIT"
grep -q 'systemd-networkd.service' "$SSHD_UNIT"
echo "  [PASS] Tablet networkd & sshd drop-in configuration verified"

echo "=== Test 3: Host NetworkManager profile & non-default route check ==="
if nmcli -t -f NAME connection show | grep -qx 'tb330fu-usb'; then
  METHOD="$(nmcli -g ipv4.method connection show tb330fu-usb)"
  ADDRS="$(nmcli -g ipv4.addresses connection show tb330fu-usb)"
  NEVER_DEF="$(nmcli -g ipv4.never-default connection show tb330fu-usb)"
  [ "$METHOD" = "manual" ]
  [ "$ADDRS" = "192.168.7.1/24" ]
  [ "$NEVER_DEF" = "yes" ]
  ip route | grep -q '^default .* dev wlan0 '
  echo "  [PASS] Host profile tb330fu-usb verified (192.168.7.1/24, never-default=yes, wlan0 default preserved)"
else
  echo "  [SKIP] Host profile tb330fu-usb not active"
fi

echo "=== Test 4: Run read-only USB-NCM diagnostic script ==="
bash "$ROOT_DIR/scripts/diag-usb-ncm.sh"
echo "TEST_USB_NCM_SUITE: VERIFIED"
