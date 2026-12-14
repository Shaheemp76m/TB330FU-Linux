#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV_PY="${ROOT_DIR}/tools/mtkclient-venv/bin/python"
MTK_PY="${ROOT_DIR}/tools/mtkclient/mtk.py"
BACKUP_DIR="${ROOT_DIR}/build/mtkclient-backups"

echo "=== TB330FU mtkclient BROM Preflight ==="
echo "Project root : ${ROOT_DIR}"

if [[ ! -x "${VENV_PY}" ]]; then
    echo "ERROR: mtkclient venv python not found at ${VENV_PY}" >&2
    exit 1
fi
if [[ ! -f "${MTK_PY}" ]]; then
    echo "ERROR: mtk.py not found at ${MTK_PY}" >&2
    exit 1
fi

echo -n "Python venv  : "
"${VENV_PY}" --version

echo -n "Dependencies : "
"${VENV_PY}" -c "import usb.core, Crypto, Cryptodome, serial, colorama; print('pyusb, pycryptodome(x), pyserial, colorama OK')"

if "${VENV_PY}" "${MTK_PY}" --help >/dev/null 2>&1; then
    echo "mtk.py CLI   : OK"
else
    echo "ERROR: mtk.py --help failed" >&2
    exit 1
fi

if grep -rqE '0e8d.*(0666|uaccess)' /etc/udev/rules.d/ /usr/lib/udev/rules.d/ 2>/dev/null; then
    echo "udev (0e8d)  : CONFIGURED (0666/uaccess)"
else
    echo "udev (0e8d)  : MISSING non-root USB permission rule"
    echo "  Install with:"
    echo "    sudo cp ${ROOT_DIR}/tools/mtkclient/Setup/Linux/52-mtk.rules /etc/udev/rules.d/"
    echo "    sudo udevadm control --reload-rules && sudo udevadm trigger"
fi

if systemctl is-active --quiet ModemManager 2>/dev/null; then
    echo "ModemManager : ACTIVE (may probe BROM/Preloader ttyACM ports; stop temporarily if handshake fails)"
else
    echo "ModemManager : inactive"
fi

mkdir -p "${BACKUP_DIR}"
echo "Backup dir   : ${BACKUP_DIR} (outside immutable firmware/)"

echo "USB devices  :"
if command -v lsusb >/dev/null 2>&1; then
    if lsusb | grep -iE '0e8d|17ef' >/dev/null 2>&1; then
        lsusb | grep -iE '0e8d|17ef' | sed 's/^/  /'
        if lsusb | grep -q '0e8d:0003'; then
            echo "USB mode     : MediaTek BROM (0e8d:0003) DETECTED"
        elif lsusb | grep -q '0e8d:2000'; then
            echo "USB mode     : MediaTek Preloader (0e8d:2000) — NOT BROM (~2s timeout; repeat Vol+ & Vol- combo)"
        else
            echo "USB mode     : Normal Android/Fastboot (not in BROM)"
        fi
    else
        echo "  (no MediaTek 0e8d or Lenovo 17ef USB device detected)"
    fi
else
    echo "  (lsusb not installed)"
fi

echo
echo "BROM entry procedure (TB330FU):"
echo "  1. Unplug USB cable and power tablet completely off (hold Power ~15s)."
echo "  2. Hold Volume Up + Volume Down simultaneously."
echo "  3. Plug USB cable into PC; release buttons after ~3s."
echo "  4. Verify '0e8d:0003' with lsusb before running read-only mtkclient commands."
