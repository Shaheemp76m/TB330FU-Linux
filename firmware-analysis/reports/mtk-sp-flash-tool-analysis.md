# Lenovo MediaTek SP Flash Tool Package Analysis (Stage 13 — Route C)

**Status:** `VERIFIED FROM FIRMWARE` (read-only text/header inspection) / `VERIFIED FROM OFFICIAL DOCUMENTATION` (MediaTek DAA/SLA) / `NOT TESTED`

---

## 1. Package & Security Mechanism Inspection

- **Package Origin (`VERIFIED FROM FIRMWARE`):** `firmware/` contains a Windows Qt4-based MediaTek SP Flash Tool bundle (`flash_tool.exe`, `Rescue.cmd`, `flash.xml`, `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth`, `SLA_Challenge.dll`, `usb_setting.xml`).
- **eFuse & Auth Requirements (`firmware/efuse_dump.txt`, `VERIFIED FROM FIRMWARE`):**
  - `sbc_en = on` (Secure Boot Control)
  - `daa_en = on` (Download Agent Authentication -> requires `MTK_AllInOne_DA-resign.bin` + `auth_sv5.auth`)
  - `sla_en = on` (Serial Link Authentication -> requires `SLA_Challenge.dll`; `firmware/sla.log` shows local RSA-2048 challenge-response `SLA version: V01.00! Compare OK!`)
  - `pl_ar_en = off` (Preloader anti-rollback disabled)
- **USB Modes (`firmware/usb_setting.xml`):**
  - `BOOTROM_VCOM`: `VID=0E8D`, `PID=0003`
  - `PRELOADER_VCOM`: `VID=0E8D`, `PID=2000`
  - `DA_HIGHSPEED_VCOM`: `VID=0E8D`, `PID=2001`

## 2. `flash.xml`, `Rescue.cmd`, & Scatter Caveat

- `flash.xml` configures `MT6768`, `EMMC`, `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth`, `BromUSB`, and `FIRMWARE_UPGRADE` (`FormatAll` + `da-download-all`).
- **Critical Discrepancy (`VERIFIED FROM FIRMWARE`):** `Rescue.cmd` passes `image\MT6768_Android_scatter.txt`, whereas `firmware/image/` contains **encrypted binary** `MT6768_Android_scatter.t` and `MT6768_Android_scatter.x`.
- **Modified vs. Stock Images (`COMMUNITY-REPORTED`):** `Grohle/de-roo-m11` reports SP Flash Tool's signed DA rejects modified/unsigned images (`STATUS_SEC_IMG_HASH_VFY_FAIL`), meaning it can only restore **official signed stock images**—and whether `flash_tool.exe` + `MT6768_Android_scatter.t` runs cleanly on Windows without an online Lenovo service account is **`UNKNOWN` / `NOT TESTED`**.
