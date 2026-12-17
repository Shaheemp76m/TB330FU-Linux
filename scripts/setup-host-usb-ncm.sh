#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Configure deterministic static IPv4 (192.168.7.1/24) on the Arch Linux host's
# USB-NCM interface via NetworkManager without affecting Wi-Fi default routing.
set -euo pipefail

CON_NAME="${CON_NAME:-tb330fu-usb}"
HOST_CIDR="${HOST_CIDR:-192.168.7.1/24}"
DRY_RUN=0
IFACE=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      echo "Usage: $0 [--dry-run] [interface]"
      exit 0
      ;;
    *) IFACE="$1" ;;
  esac
  shift
done

find_ncm_iface() {
  for netdir in /sys/class/net/*; do
    [ -d "$netdir" ] || continue
    name="$(basename "$netdir")"
    drv="$(readlink "$netdir/device/driver" 2>/dev/null || true)"
    case "${drv##*/}" in
      cdc_ncm|rndis_host|cdc_ether)
        echo "$name"
        return 0
        ;;
    esac
  done
  return 1
}

if [ -z "$IFACE" ]; then
  IFACE="$(find_ncm_iface || true)"
fi

if [ -z "$IFACE" ]; then
  echo "ERROR: No USB-NCM interface (cdc_ncm) detected on host." >&2
  exit 1
fi

echo "Detected USB-NCM host interface: $IFACE ($HOST_CIDR, never-default=yes)"
if [ "$DRY_RUN" -eq 1 ]; then
  echo "DRY_RUN: nmcli connection add type ethernet ifname $IFACE con-name $CON_NAME ipv4.method manual ipv4.addresses $HOST_CIDR ipv4.never-default yes ipv6.method link-local connection.autoconnect yes"
  exit 0
fi

nmcli connection delete "$CON_NAME" >/dev/null 2>&1 || true
nmcli connection add type ethernet \
  ifname "$IFACE" \
  con-name "$CON_NAME" \
  ipv4.method manual \
  ipv4.addresses "$HOST_CIDR" \
  ipv4.never-default yes \
  ipv6.method link-local \
  connection.autoconnect yes
nmcli connection up "$CON_NAME"

echo "=== Host interface & routes ==="
ip -br addr show dev "$IFACE"
ip route
