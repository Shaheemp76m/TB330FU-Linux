# Recovery Plan — Lenovo Tab M11 (TB330FU)

**Status:** `BLOCKED` for physical-device boot experiments (`NOT TESTED` on target hardware; exact stock firmware images not yet acquired).

## Mandatory Safety Rules

1. **Physical-device boot experiments are `BLOCKED`** until an exact stock firmware package matching `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (`S2003138_261010_ROW`) is acquired, checksummed, and verified.
2. **Never mix firmware variants:** Do not flash `TB330XU` images or mismatched `boot` / `vendor_boot` images.
3. **No bootloader-unlock workarounds:** Per project safety rules, we do **not** attempt unauthorized unlock exploits, security bypasses, or unverified BROM/download-mode manipulations.

## Official Lenovo Recovery Path (`UNVERIFIED` / `NOT TESTED` on This Unit)

- **Official Tool:** **Lenovo Software Fix** (formerly Rescue and Smart Assistant / LMSA) for Windows 10/11 (`https://pcsupport.lenovo.com/us/en/downloads/ds101291-rescue-and-smart-assistant-lmsa`).
- **Mechanism:** Downloads the official stock ROM matching the device model (`TB330FU`) and serial number, then flashes stock firmware via fastboot/rescue mode (note: wipes all user data).
- **Requirement for This Project:** Before any future tablet modification is even considered, we must obtain and verify the exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` stock images (`boot.img`, `vendor_boot.img`, `dtbo.img`, `vbmeta.img`) with SHA-256 checksums stored off-device.

## Official Bootloader Unlocking Situation

- **Observed Device State (`VERIFIED` via ADB):**
  - `ro.boot.flash.locked = 1` (locked)
  - `ro.boot.verifiedbootstate = green`
  - `ro.boot.vbmeta.device_state = locked`
  - `sys.oem_unlock_allowed = 0` (OEM unlocking disabled)
- **Known Lenovo ZUI / TB330FU Constraint (Community & Lenovo Forum Reports):**
  - Standard Android unlocking requires enabling **OEM Unlocking** in **Developer options** first.
  - On newer Lenovo/ZUI builds for `TB330FU`, standard `fastboot flashing unlock` is reported to fail with `unlock_ability = 0` or `Sn Image Auth fail` (requiring a Lenovo-signed `sn.img` unlock token tied to the device hardware ID, which Lenovo has restricted).
  - **Current Status:** **OEM Unlocking toggle is selectable (not greyed out) in Developer options** (reported by user on `2026-12-10`, left disabled). Fastboot `sn.img` / unlock behavior remains `NOT TESTED` until stock firmware is backed up.

## Pre-Modification Backup Checklist (Gate Before Any Flashing)

- [x] Confirm exact model (`TB330FU`), board (`barley_row_wifi`), and active slot (`_a`).
- [x] Check `ro.boot.flash.locked` (`1`) and `ro.boot.verifiedbootstate` (`green`).
- [x] Confirm whether official **OEM Unlocking** is available in Developer options (selectable, left OFF).
- [ ] Acquire exact stock Lenovo firmware package for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`.
- [ ] Extract and SHA-256 verify `boot_a/b`, `vendor_boot_a/b`, `dtbo_a/b`, `vbmeta_a/b` off-device.
- [ ] Verify `fastboot` connectivity and official Software Fix / restoration path.

## Recovery Tiers (Reference Only — `NOT TESTED`)

| Failure Scenario | Recovery Mechanism | Status on Our Unit |
|---|---|---|
| **Userspace / Desktop fails to start** | USB NCM (`usb0`) SSH access; fallback to TTY or SD card root (`mmcblk1p1`) | `NOT TESTED` |
| **Bad `vendor_boot` or `boot` image (bootloop)** | Boot into `fastboot` and flash known-good stock `vendor_boot_<slot>` / `boot_<slot>` | `NOT TESTED` |
| **Full stock restoration** | Lenovo Software Fix (Windows) with exact `TB330FU` stock ROM | `NOT TESTED` |
