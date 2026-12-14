# TB330FU Stock Recovery Procedure Research (Stage 12B / 12I)

**Status:** `RECOVERY DOCUMENTED` / `FIRMWARE COMPLETE` / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Available Restoration Tools

1. **Linux `fastboot` (`/usr/bin/fastboot` on Arch host):**
   - Applicable when `lk.img` is functional and bootloader is unlocked.
   - Restores `boot`, `vendor_boot`, `dtbo`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `super`, and `userdata` from `firmware/image/`.
2. **Windows MediaTek SP Flash Tool (`firmware/flash_tool.exe` + `Rescue.cmd` + `flash.xml`):**
   - Targets MediaTek `BromUSB` using `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth`, `SLA_Challenge.dll`, and encrypted scatter files (`MT6768_Android_scatter.t` / `.x`).
   - Intended for low-level recovery if `lk` is inaccessible; **untested** on this unit and subject to Lenovo SLA/DA authentication behavior.
3. **Lenovo Software Fix (Windows):**
   - Official Lenovo GUI tool; downloads/restores stock ROM by model/serial.

## 2. Known Bootloader Unlock Constraint (`BLOCKED` Until Verified)

- `TB330FU` currently has `ro.boot.flash.locked=1`, `ro.boot.verifiedbootstate=green`, `sys.oem_unlock_allowed=0` (OEM Unlocking toggle is selectable in Developer Options, kept OFF).
- Community reports indicate `TB330FU` ZUI builds may require a device-specific Lenovo `sn.img` unlock token (`Sn Image Auth fail` on generic `fastboot flashing unlock`). This has **not** been tested on our physical tablet.
