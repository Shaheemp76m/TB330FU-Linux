#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then
    echo "Run as root: sudo $0" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "[1/6] Fixing ownership and permissions on tb330fu units/scripts..."
chown root:root \
    /etc/systemd/system/tb330fu-touch.service \
    /usr/local/libexec/tb330fu-touch.sh \
    /usr/local/libexec/tb330fu-audio.sh
chmod 0644 /etc/systemd/system/tb330fu-touch.service
chmod 0755 /usr/local/libexec/tb330fu-touch.sh /usr/local/libexec/tb330fu-audio.sh

echo "[2/6] Fixing /dev/fuse permissions and installing udev rule..."
install -D -m 0644 \
    "${REPO_ROOT}/rootfs/overlay/etc/udev/rules.d/99-tb330fu-fuse.rules" \
    /etc/udev/rules.d/99-tb330fu-fuse.rules
[[ -e /dev/fuse ]] && chmod 0666 /dev/fuse
udevadm control --reload-rules

echo "[3/6] Overriding missing kernel modules in /etc/modules-load.d and masking gpt-auto-generator..."
install -D -m 0644 \
    "${REPO_ROOT}/rootfs/overlay/etc/modules-load.d/bluez.conf" \
    /etc/modules-load.d/bluez.conf
install -D -m 0644 \
    "${REPO_ROOT}/rootfs/overlay/etc/modules-load.d/pkcs8.conf" \
    /etc/modules-load.d/pkcs8.conf
mkdir -p /etc/systemd/system-generators
ln -sf /dev/null /etc/systemd/system-generators/systemd-gpt-auto-generator

echo "[4/6] Disabling completed tb330fu-firstboot.service..."
systemctl disable tb330fu-firstboot.service 2>/dev/null || true
systemctl daemon-reload

echo "[5/6] Removing leftover .bak and ~ backup files..."
rm -f \
    /etc/motd.bak \
    /etc/systemd/system/tb330fu-bt.service.bak \
    /etc/systemd/system/tb330fu-hyprland.service.bak \
    /etc/systemd/system/tb330fu-thermalguard.service.bak \
    /etc/wireplumber/wireplumber.conf.d/51-lenovo-m11-audio.conf.bak \
    /etc/pacman.d/gnupg/pubring.gpg~ \
    /usr/local/bin/tb330fu-tty.bak \
    /usr/local/libexec/tb330fu-wifi.sh.bak \
    /usr/libexec/tb330fu-cpufreq.sh.bak \
    /usr/libexec/tb330fu-gpu.sh.bak \
    /usr/libexec/tb330fu-thermalguard.bak \
    /usr/local/sbin/tb330fu-powerd.bak

echo "[6/6] Removing orphan packages, cleaning pacman cache, and vacuuming journal..."
orphans="$(pacman -Qdtq || true)"
if [[ -n "${orphans}" ]]; then
    pacman -Rns --noconfirm ${orphans}
fi
pacman -Sc --noconfirm
journalctl --vacuum-size=32M

echo "Done. Also run as user (without sudo): systemctl --user restart xdg-document-portal.service"
