#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Read-only USB-NCM & SSH diagnostics for TB330FU-Linux (host or tablet).
# Never flashes, formats, modifies partitions, or reboots the device.
set -euo pipefail

echo "=== Host/Device Identity ==="
uname -a

echo ""
echo "=== USB Gadget / Enumeration ==="
if [ -d /sys/class/udc ] && [ -n "$(ls -A /sys/class/udc 2>/dev/null || true)" ]; then
  for u in /sys/class/udc/*; do
    echo "UDC $(basename "$u"): state=$(cat "$u/state" 2>/dev/null || echo unknown) speed=$(cat "$u/current_speed" 2>/dev/null || echo unknown)"
  done
  if [ -d /sys/kernel/config/usb_gadget/tb330fu ]; then
    g=/sys/kernel/config/usb_gadget/tb330fu
    echo "ConfigFS gadget: UDC=$(cat "$g/UDC" 2>/dev/null || echo unbound) ifname=$(cat "$g/functions/ncm.usb0/ifname" 2>/dev/null || echo unknown)"
  fi
fi
if command -v lsusb >/dev/null 2>&1; then
  lsusb | grep -iE "1d6b:0104|tb330fu|17ef:" || echo "No 1d6b:0104 gadget matched in lsusb"
fi

echo ""
echo "=== USB-NCM Interfaces & Addresses ==="
found_iface=0
for netdir in /sys/class/net/*; do
  [ -d "$netdir" ] || continue
  name="$(basename "$netdir")"
  drv="$(readlink "$netdir/device/driver" 2>/dev/null || true)"
  drv="${drv##*/}"
  if [ "$name" = "usb0" ] || [ "$drv" = "cdc_ncm" ] || [ "$drv" = "g_ether" ]; then
    found_iface=1
    echo "Interface $name (driver=${drv:-unknown}, state=$(cat "$netdir/operstate" 2>/dev/null || echo unknown), mac=$(cat "$netdir/address" 2>/dev/null || echo unknown))"
    ip -br addr show dev "$name" || true
  fi
done
[ "$found_iface" -eq 1 ] || echo "No usb0 or cdc_ncm interface present"

echo ""
echo "=== IPv4 Routing Table ==="
ip route

echo ""
echo "=== Network & SSH Service Status ==="
for svc in NetworkManager systemd-networkd tb330fu-usb-ncm tb330fu-otg sshd; do
  if systemctl list-unit-files "$svc.service" >/dev/null 2>&1; then
    st="$(systemctl is-active "$svc" 2>/dev/null || true)"
    echo "service $svc: ${st:-unknown}"
  fi
done

echo ""
echo "=== Recent Kernel USB/NCM Events ==="
if journalctl -k -n 200 --no-pager 2>/dev/null | grep -iE "cdc_ncm|musb|ncm|extcon|tcpc|enp0s20u|usb0" | tail -n 15; then
  :
elif dmesg 2>/dev/null | grep -iE "cdc_ncm|musb|ncm|extcon|tcpc|enp0s20u|usb0" | tail -n 15; then
  :
else
  echo "(kernel ring buffer requires privileges or no matching events)"
fi

echo ""
echo "=== Tablet Reachability (192.168.7.2:22) ==="
if ping -c 1 -W 1 192.168.7.2 >/dev/null 2>&1; then
  echo "ping 192.168.7.2: OK"
  if command -v nc >/dev/null 2>&1 && nc -z -w 2 192.168.7.2 22 >/dev/null 2>&1; then
    echo "tcp 192.168.7.2:22 (SSH): OPEN"
  elif timeout 2 bash -c '</dev/tcp/192.168.7.2/22' >/dev/null 2>&1; then
    echo "tcp 192.168.7.2:22 (SSH): OPEN"
  else
    echo "tcp 192.168.7.2:22 (SSH): CLOSED/TIMEOUT"
  fi
else
  echo "ping 192.168.7.2: UNREACHABLE"
fi
