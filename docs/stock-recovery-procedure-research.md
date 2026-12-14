# TB330FU Stock Recovery Procedure Research (Stage 12B / 12I)

**Status:** `Level 1` (Candidate Tools Identified) / `Level 0` Complete (`FIRMWARE COMPLETE`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Available Restoration Tools

1. **Linux `fastboot` (`/usr/bin/fastboot` on Arch host):**
   - Applicable when `lk.img` is functional and bootloader is unlocked.
   - Restores `boot`, `vendor_boot`, `dtbo`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `super`, and `userdata` from `firmware/image/`.
- **Windows MediaTek SP Flash Tool (`firmware/flash_tool.exe` + `Rescue.cmd` + `flash.xml`):**
  - Targets MediaTek `BromUSB` (`PID 0003`/`2000`) using `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth` (`daa_en=on`), `SLA_Challenge.dll` (`sla_en=on`, RSA-2048 challenge-response logged in `sla.log`), and encrypted scatter files (`MT6768_Android_scatter.t`/`.x`).
  - **Stage 14 Critical Findings:** `Rescue.cmd` references a missing `MT6768_Android_scatter.txt` (only encrypted `.t`/`.x` exist), and `flash.xml` enables `FIRMWARE_UPGRADE` + `FormatAll` + `da-download-all` whose partition exclusions cannot be verified without the plaintext scatter file. **Do not execute blindly.**
- **Lenovo Software Fix (Windows, `ht102605`):**
  - Official Lenovo Windows 10/11 Rescue tool; requires Lenovo ID and USB drivers (`TB330FU` exact support is `COMMUNITY-REPORTED`; Windows launch/recognition `NOT TESTED`).

## 2. Fastboot Protocol vs. Unlock Constraint (`Stage 13` Correction)

- `fastboot` (`37.0.0p1-android-tools` on Arch host) exposes **read-only** queries (`getvar all`, `getvar is-userspace`) even when locked, but **rejects** writes (`flash`/`erase`) while `ro.boot.flash.locked=1`.
- Community evidence on exact build `17.0.502_ST_261010` (`Grohle/de-roo-m11`) reports `fastboot flashing unlock` does **not** exist on this `lk` bootloader (`Sn Image Auth fail` without Lenovo `sn.img`, or requires BROM `mtkclient` which violates `AI_RULES.md` §3.3). Official unlock & Windows Rescue execution remain **`NOT TESTED`**.
