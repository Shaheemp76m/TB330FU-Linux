# Stage 20 — TB330FU Bootloader Unlock Preparation

**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MT8786 / MT6768)  
**Firmware:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15 / ZUI 17)  
**Scope:** Verification of Stage 19 backups, read-only `seccfg.bin` inspection, `mtkclient` compatibility check, and exact unlock command sequence for review. **No unlock, write, or erase was executed.**

---

## 1. Backup Integrity Verification

Verified `sha256sum -c build/mtkclient-backups/SHA256SUMS`: **13/13 OK** (`400 MiB` total):
- `seccfg.bin` (`8.0M`), `proinfo.bin` (`3.0M`), `nvdata.bin` (`64M`), `nvram.bin` (`64M`), `persist.bin` (`48M`)
- `lk_a.bin` (`2.0M`), `lk_b.bin` (`2.0M`)
- `vbmeta_a.bin` (`8.0M`), `vbmeta_b.bin` (`8.0M`)
- `boot_a.bin` (`32M`), `boot_b.bin` (`32M`)
- `vendor_boot_a.bin` (`64M`), `vendor_boot_b.bin` (`64M`)

---

## 2. Read-Only `seccfg.bin` Inspection & `mtkclient` Compatibility

Inspected `build/mtkclient-backups/seccfg.bin` (`8,388,608` bytes) read-only:
- **Magic (`0x00`):** `4d 4d 4d 4d` (`MMMM`, `0x4D4D4D4D`)
- **Version (`0x04`):** `04 00 00 00` (`SecCfgV4`)
- **Struct size (`0x08`):** `3c 00 00 00` (`60` bytes)
- **Lock state (`0x0C`):** `01 00 00 00` (`1` — locked)
- **End marker (`0x18`):** `45 45 45 45` (`EEEE`)

Cross-checked `tools/mtkclient/mtkclient/Library/DA/xflash/extension/xflash.py` (lines 825–849):
- `xflash.seccfg()` specifically handles `0x4D4D4D4D` using `SecCfgV4` and reports `Successfully wrote seccfg.` — matching `Grohle/de-roo-m11` (`SecCfgV4 - hwtype found: V4`).

---

## 3. Expected Data Wipe & Boot Consequences

1. **Mandatory Factory Reset:** Unlocking triggers a full `userdata` wipe on first boot. Back up any personal files before proceeding.
2. **Orange State Warning:** Booting with an unlocked bootloader displays the Android Verified Boot `ORANGE` state warning (`Your device has been unlocked and can't be trusted`).
3. **Unlocked State:** `ro.boot.flash.locked=0` and `fastboot getvar unlocked` -> `yes`, enabling `fastboot flash` on `boot_a/b`, `vendor_boot_a/b`, and `vbmeta_a/b`.
4. **OTA & Warranty:** Official Lenovo OTA updates will stop working.

---

## 4. Exact Command Sequence (For Review — NOT Executed)

1. **Start `mtkclient` listener first** (required so BROM `0e8d:0003` is caught before the ~2 s timeout):
   ```bash
   tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py da seccfg unlock
   ```
2. **Enter BROM on the tablet:** Unplug USB, power completely off (hold Power ~15 s), hold **Vol+ + Vol−**, plug USB in, release after ~3 s.
3. **Power off / reset after `Successfully wrote seccfg.`:**
   ```bash
   tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py reset
   ```
4. **Power on & verify:**
   ```bash
   adb shell getprop ro.boot.flash.locked   # expected: 0
   fastboot getvar unlocked                 # expected: yes
   ```

---

## 5. Rollback Limitations & Recovery Requirements

- **Relocking (`seccfg lock` / restoring `seccfg.bin`):** Only safe if `boot_a/b`, `vendor_boot_a/b`, `vbmeta_a/b`, and `lk_a/b` are **100% stock**. Relocking with modified partitions will fail Verified Boot and refuse to boot.
- **Recovery baseline:** Our verified `build/mtkclient-backups/*.bin` backups (`seccfg`, `lk_a/b`, `boot_a/b`, `vendor_boot_a/b`, `vbmeta_a/b`, `nvram`, `nvdata`, `proinfo`, `persist`) can be restored over BROM (`0e8d:0003`) using `mtkclient` if needed.
