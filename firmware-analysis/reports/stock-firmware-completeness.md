# TB330FU Stock Firmware Completeness Assessment (Stage 12A)

**Status:** `VERIFIED FROM FIRMWARE` (read-only audit of `firmware/` -> `/mnt/extra/TB330FU_firmware`)  
**Target Build:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (`Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys`)  
**Machine-Readable Inventory:** [firmware-inventory.json](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/firmware-inventory.json), [firmware-inventory.csv](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/firmware-inventory.csv), [checksums.sha256](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/checksums.sha256)

---

## 1. Package Classification

- **Type:** Lenovo / MediaTek SP Flash Tool factory package (`110` files, ~`11 GiB` total), containing `flash_tool.exe`, `Rescue.cmd`, `flash.xml`, `MTK_AllInOne_DA-resign.bin`, `auth_sv5.auth`, `SLA_Challenge.dll`, encrypted scatter files (`MT6768_Android_scatter.t` / `.x`), and raw/sparse partition images under `firmware/image/`.
- **Build Identity:** `avbtool info_image` on `boot.img`, `vendor_boot.img`, `dtbo.img`, and `vbmeta.img` confirms exact match to `S2003138_261010_ROW` (`TB330FU`, Android 15).

---

## 2. Partition Image Inventory & Classification

| File (`firmware/image/`) | Size (B) | SHA-256 (prefix) | Partition | Status | Recovery Role |
|---|---:|---|---|---|---|
| `preloader_barley_row_wifi.bin` | `328,636` | `185a7da4...` | `preloader` (`mmcblk0boot0/1`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (BROM/SP Flash) |
| `lk.img` | `1,319,088` | `0fb755ce...` | `lk` (`p27`/`p45`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (bootloader) |
| `boot.img` | `33,554,432` | `307712f0...` | `boot` (`p28`/`p46`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (GKI 6.6.118) |
| `vendor_boot.img` | `67,108,864` | `c6020f15...` | `vendor_boot` (`p29`/`p47`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (DTB + ramdisks) |
| `dtbo.img` | `8,388,608` | `48acb30e...` | `dtbo` (`p31`/`p49`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `vbmeta.img` | `12,288` | `3f0eeae5...` | `vbmeta` (`p8`/`p11`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (AVB root) |
| `vbmeta_system.img` | `4,096` | `279cccab...` | `vbmeta_system` (`p9`/`p12`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `vbmeta_vendor.img` | `4,096` | `ac1841a4...` | `vbmeta_vendor` (`p10`/`p13`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `tee.img` | `2,153,312` | `2dfddf38...` | `tee` (`p32`/`p50`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `gz.img` | `3,059,024` | *(in csv)* | `gz` (`p26`/`p44`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `scp.img` | `659,024` | `a4abb2bb...` | `scp` (`p24`/`p42`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `spmfw.img` | `49,360` | `aa8e2121...` | `spmfw` (`p23`/`p41`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `sspm.img` | `503,184` | `5b88b0e3...` | `sspm` (`p25`/`p43`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `md1img.img` | `4,288` | `296f1ec7...` | `md1img` (`p22`/`p40`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` |
| `logo.bin` | `3,875,520` | *(in csv)* | `logo` | `PRESENT` / `VERIFIED` | `NOT REQUIRED` (boot splash) |
| `super.img` | `9,351,327,888` | `16c98486...` | `super` (`p51`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (Android OS) |
| `userdata.img` | `2,855,260` | *(in csv)* | `userdata` (`p52`) | `PRESENT` / `VERIFIED` | `REQUIRED FOR RECOVERY` (clean /data) |
| `vendor_dlkm.img` | `12,361,728` | `d0106eec...` | inside `super` | `PRESENT` / `VERIFIED` | `NOT REQUIRED` standalone (`super` has it) |
| `system_dlkm.img` | `7,331,840` | `cfbca0c3...` | inside `super` | `PRESENT` / `VERIFIED` | `NOT REQUIRED` standalone (`super` has it) |
| `odm_dlkm.img` | `348,160` | `4b025079...` | inside `super` | `PRESENT` / `VERIFIED` | `NOT REQUIRED` standalone (`super` has it) |
| `init_boot.img` | — | — | `init_boot` (`p30`/`p48`) | `MISSING` (as file) | Packed as `vendor_ramdisk02` in `vendor_boot.img` |
| `recovery.img` | — | — | — | `MISSING` (as file) | Packed as `vendor_ramdisk01` in `vendor_boot.img` |
| `MT6768_Android_scatter.t` / `.x` | `24,976` / `42,336` | `b9c8ec02...` / `4dd00caf...` | Flash layout | `PRESENT` / `UNVERIFIED` (encrypted binary) | `REQUIRED FOR RECOVERY` (SP Flash Tool) |
