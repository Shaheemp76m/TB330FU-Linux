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

## 3. Live BROM Detection Result & Instability Stop

Preflight run (`./scripts/mtkclient-preflight.sh`):
- **Python venv:** `Python 3.14.10` (`pyusb`, `pycryptodome`, `pycryptodomex`, `pyserial`, `colorama` OK)
- **`mtk.py` CLI:** `MTK Flash/Exploit Client V2.1.4` OK
- **`ModemManager`:** `inactive`
- **`udev (0e8d)`:** `CONFIGURED (0666/uaccess)` (`/etc/udev/rules.d/52-mtk.rules` installed)

Live `mtkclient` connection attempt (`tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py printgpt`):
- **Device detected & SoC identified:**
  - `Preloader - Detected regular mode !`
  - `CPU: MT6768/MT6769(Helio P65/G85 k68v1)`
  - `HW version: 0x0`
  - `WDT: 0x10007000`, `Uart: 0x11002000`
  - `Brom payload addr: 0x100a00`, `DA payload addr: 0x201000`, `CQ_DMA addr: 0x10212000`, `Var1: 0x25`
- **Failure point (stopped per safety rule):**
  - At `Preloader - Disabling Watchdog...` (`setreg_disablewatchdogtimer` -> `write32(0x10007000, ...)`), USB disconnected with:
    `DeviceClass - USBError(5, 'Input/Output Error')` -> `struct.error: unpack requires a buffer of 2 bytes`
  - Post-failure `lsusb` confirmed the tablet had dropped off the USB bus.
- **Assessment:** Initial SoC identification succeeded, but BROM/Preloader communication was **unstable during watchdog disable** (likely either a Preloader `0e8d:2000` ~2 s timeout or ZUI 17 WDT/BROM hardening). Per Stage 19 safety rules, **we stopped without reading/writing partitions or running `--skipwdt`**.

### `--skipwdt` Purpose & Risks (Documented Before Any Future Use)
- **Purpose:** Skips `setreg_disablewatchdogtimer()` (`write32` to `0x10007000`) during `preloader.init()`.
- **Risks:** Without disabling the hardware watchdog timer, the SoC will automatically reset if the DA upload or read/write transfer stalls beyond the WDT timeout. Never use `--skipwdt` for write operations; if ever tested for read-only `printgpt` / `r`, ensure a full power-off and stable `0e8d:0003` BROM enumeration first.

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


### Repeated Preloader (`0e8d:2000`) Observation
Across three consecutive connection attempts holding **Vol+ + Vol−** on `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`:
- `lsusb` enumerated **`0e8d:2000 MediaTek Inc. MT65xx Preloader`** rather than `0e8d:0003` (BROM).
- `mtk.py printgpt` either stalled at `Preloader - Disabling Watchdog...` (`0x10007000`) or looped on `Port - Handshake failed after retries`.
- **Conclusion:** On this ZUI 17.0.502 unit, Vol+ + Vol− enters Preloader (`0e8d:2000`), not BROM (`0e8d:0003`). Per Stage 19 safety rules, no partition reads/writes or `--skipwdt` workarounds were forced.

## 5. Verified BROM Detection & Read-Only Backup Results

- **BROM Connection:** `Preloader - BROM mode detected.`
  - `CPU: MT6768/MT6769(Helio P65/G85 k68v1)`
  - `HW code: 0x707`, `HW subcode: 0x8a00`, `HW Ver: 0xca00`, `SW Ver: 0x0`
  - `Target config: 0xe7` (`SBC: True`, `SLA: True`, `DAA: True`, `Mem read/write auth: True`)
  - `Total disk size: 0x0000000e67800000` (`0x000000000733c000` sectors)
- **Read-Only Partition Backups (`build/mtkclient-backups/`):**
  - `seccfg.bin`, `proinfo.bin`, `nvdata.bin`, `nvram.bin`, `persist.bin`, `lk_a.bin`, `lk_b.bin`, `vbmeta_a.bin`, `vbmeta_b.bin`, `boot_a.bin`, `boot_b.bin`, `vendor_boot_a.bin`, `vendor_boot_b.bin`
  - Verified with `sha256sum -c build/mtkclient-backups/SHA256SUMS`.
- **Tablet State:** Unmodified; no `seccfg unlock`, no writes, and no erasures were executed.
