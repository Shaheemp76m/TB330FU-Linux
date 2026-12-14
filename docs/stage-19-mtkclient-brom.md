# Stage 19 — `mtkclient` BROM Detection & Read-Only Backup

**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, codename `barley_row_wifi`, MT8786 / MT6768)  
**Firmware:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15, ZUI 17)  
**Host:** Arch Linux (`Python 3.14.10`, `libusb 1.0.30`)  
**Scope:** Host `mtkclient` setup, udev/USB preflight, read-only BROM detection, and verified partition backups. **No `seccfg unlock`, no partition writes, no erasures, and no security bypasses.**

---

## 1. Community & Upstream Research (`Grohle/de-roo-m11` & `bkerler/mtkclient`)

### 1.1 `Grohle/de-roo-m11` TB330FU Findings
Inspected `Grohle/de-roo-m11` (tested on the exact same build `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`):
- **BROM Entry Procedure:**
  1. Unplug the USB cable.
  2. Power the tablet completely off (hold Power ~15 s).
  3. Hold **Volume Up + Volume Down** simultaneously.
  4. Plug the USB cable into the Linux PC and release after ~3 s.
  5. Verify `lsusb | grep 0e8d` shows **`0e8d:0003`** (BROM). If it shows `0e8d:2000`, that is Preloader (~2 s timeout; `Need AUTH file`), so repeat the button combo.
- **Linux vs. Windows:** Linux (`libusb` / `pyusb`) avoids the Windows `wdm_usb` serial driver race against the ~2 s BROM window.
- **Read-Only Backup Partition Set:** `seccfg`, `proinfo`, `nvdata`, `nvram`, `persist`, `lk_a`, `lk_b`, `vbmeta_a`, `vbmeta_b`, `boot_a`, `boot_b`, `vendor_boot_a`, `vendor_boot_b`.
- **`mtk.py multi` Syntax:** Commands must be separated by `;` **without spaces** (e.g., `r seccfg out/seccfg.bin;r boot_a out/boot_a.bin`), otherwise `mtkclient` parses an empty command and aborts.

### 1.2 `mtkclient` Watchdog & `--skipwdt` Notes
- On MT6768 devices, `mtkclient` normally interacts with the MediaTek hardware watchdog timer (WDT) during preloader/BROM handshake and exploit setup.
- **`--skipwdt`** skips initializing/disabling the WDT. It is an experimental troubleshooting flag for connection hangups (`Disabling Watchdog` loops): if WDT remains active while the device stalls, the tablet may reset mid-transfer. **Do not use `--skipwdt` by default**; only consider it for read-only diagnostics if standard BROM handshake hangs, and document the risk.

---

## 2. Isolated `mtkclient` Setup & USB Preflight

- **Upstream source:** `https://github.com/bkerler/mtkclient` cloned (shallow) to `tools/mtkclient/` (gitignored).
- **Isolated Python venv:** `tools/mtkclient-venv/` (gitignored) with `pyusb`, `pycryptodome`, `pycryptodomex`, `colorama`, `pyserial`, `wheel`, `setuptools`.
- **Preflight script:** [mtkclient-preflight.sh](file:///home/ross/projects/TB330FU-Linux/scripts/mtkclient-preflight.sh)
- **udev rule (`0e8d`):** `tools/mtkclient/Setup/Linux/52-mtk.rules` grants `MODE="0666", TAG+="uaccess"` for MediaTek USB vendor ID `0e8d`. Installing to `/etc/udev/rules.d/52-mtk.rules` requires `sudo`.
- **Backup directory:** `build/mtkclient-backups/` (outside immutable `firmware/`).

---

## 3. Preflight Results & Current Blockers

Preflight run (`./scripts/mtkclient-preflight.sh`):
- **Python venv:** `Python 3.14.10` (`pyusb`, `pycryptodome`, `pycryptodomex`, `pyserial`, `colorama` OK)
- **`mtk.py` CLI:** `MTK Flash/Exploit Client V2.1.4` OK
- **`ModemManager`:** `inactive` (will not race BROM ports)
- **`udev (0e8d)`:** **MISSING** non-root USB permission rule (`/etc/udev/rules.d/52-mtk.rules` requires `sudo`)
- **USB state:** `Bus 001 Device 036: ID 17ef:7e7d Lenovo TB330FU` (normal Android mode, **not BROM `0e8d:0003`**)

**Remaining blockers before read-only BROM backup can execute:**
1. Install `/etc/udev/rules.d/52-mtk.rules` with `sudo` and reload udev.
2. Physically power off the tablet and plug in USB while holding **Vol+ + Vol−** to enter BROM (`0e8d:0003`).

---

## 4. Planned Read-Only BROM Detection & Backup Commands (Post-BROM Entry)

Once `lsusb` shows `0e8d:0003`:
```bash
# 1. Read-only SoC & GPT table inspection
tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py printgpt

# 2. Read-only backup of critical partitions outside firmware/
mkdir -p build/mtkclient-backups
tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py multi "\
r seccfg build/mtkclient-backups/seccfg.bin;\
r proinfo build/mtkclient-backups/proinfo.bin;\
r nvdata build/mtkclient-backups/nvdata.bin;\
r nvram build/mtkclient-backups/nvram.bin;\
r persist build/mtkclient-backups/persist.bin;\
r lk_a build/mtkclient-backups/lk_a.bin;\
r lk_b build/mtkclient-backups/lk_b.bin;\
r vbmeta_a build/mtkclient-backups/vbmeta_a.bin;\
r vbmeta_b build/mtkclient-backups/vbmeta_b.bin;\
r boot_a build/mtkclient-backups/boot_a.bin;\
r boot_b build/mtkclient-backups/boot_b.bin;\
r vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin;\
r vendor_boot_b build/mtkclient-backups/vendor_boot_b.bin"

# 3. Verify backup integrity
sha256sum build/mtkclient-backups/*.bin > build/mtkclient-backups/SHA256SUMS
```

