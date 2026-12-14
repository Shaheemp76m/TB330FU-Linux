# TB330FU Stock Firmware Recovery Plan (Stage 12B)

**Status:** `FIRMWARE COMPLETE` / `RECOVERY DOCUMENTED` / `RECOVERY TOOL AVAILABLE` (Windows `flash_tool.exe` in package + `fastboot` on Arch) / `NOT TESTED` / `BLOCKED` (no physical device modification authorized)

---

## 1. Recovery Prerequisites

- **Exact Device & Build:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`), `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (`S2003138_261010_ROW`).
- **Two Recovery Mechanisms Present:**
  1. **Fastboot (Unlocked Bootloader Required, LK Functional):** Linux host `fastboot` (`/usr/bin/fastboot`) flashing verified `boot`, `vendor_boot`, `dtbo`, `vbmeta*`, `super` (or `userdata`).
  2. **MediaTek SP Flash Tool (`firmware/flash_tool.exe` + `Rescue.cmd`, Windows Host):** Uses `BromUSB`, `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth`, and `SLA_Challenge.dll` against encrypted scatter files. Works even if `lk` or `boot` is corrupted, provided MediaTek BROM/Preloader USB responds and Lenovo's SLA/DA authentication succeeds without online-only server auth (`UNKNOWN` / `NOT TESTED` on this machine).
- **Bootloader & AVB State (`VERIFIED`):** Currently `ro.boot.flash.locked = 1`, `ro.boot.verifiedbootstate = green`. Rollback index in `vbmeta`/`boot`/`vendor_boot`/`dtbo` is `0`.

---

## 2. Recovery Scenarios

| # | Scenario | What Remains Accessible | Restoration Method | Uncertainties |
|---|---|---|---|---|
| 1 | Linux rootfs corruption | `stage1` initramfs Emergency Recovery + `lk` `fastboot` | Fix/re-image Linux `userdata` (`mmcblk0p52`) or flash stock `userdata.img` | `NOT TESTED` |
| 2 | Linux initramfs failure | `lk` `fastboot` (volume key) + slot `_b` if untouched | `fastboot flash vendor_boot_<slot> stock_vendor_boot.img` | Requires unlocked bootloader |
| 3 | Linux kernel boot failure | `lk` `fastboot` | `fastboot flash boot_<slot> stock_boot.img` | Requires unlocked bootloader |
| 4 | Incorrect `boot.img` | `lk` `fastboot` | Flash stock `boot.img` | Requires unlocked bootloader |
| 5 | Incorrect `vendor_boot.img` | `lk` `fastboot` | Flash stock `vendor_boot.img` | Requires unlocked bootloader |
| 6 | AVB verification failure | `lk` `fastboot` (red/orange state) | Flash stock `vbmeta*` + `boot` + `vendor_boot` + `dtbo` | Locked device rejects unsigned images |
| 7 | Bootloader (`lk`) inaccessible | MediaTek BROM / Preloader USB (`BromUSB`) | Windows `flash_tool.exe` (`Rescue.cmd`) or Lenovo Software Fix | `auth_sv5.auth` / `SLA_Challenge.dll` offline behavior `NOT TESTED` |
| 8 | Android `super` modified | `lk` `fastboot` / `fastbootd` / SP Flash Tool | Flash stock `super.img` (`9.35 GB`) | Large flash time |
| 9 | Damaged GPT / partition metadata | MediaTek BROM + SP Flash Tool | Full `FIRMWARE_UPGRADE` (`flash.xml`) — **never** erase `nvram`/`nvcfg`/`nvdata`/`persist` | `MT6768_Android_scatter.t` encrypted |
| 10 | Device not detected on USB | Hardware power-cycle (hold Power 10-15s) / BROM | Re-enter `fastboot` or BROM; Windows MediaTek VCOM driver required for SP Flash | Driver/SLA auth `NOT TESTED` |
