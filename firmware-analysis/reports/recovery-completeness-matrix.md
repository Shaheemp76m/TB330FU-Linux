# TB330FU Recovery Completeness Matrix (Stage 12B)

**Status:** `FIRMWARE COMPLETE` / `NOT TESTED` (`RESTORATION TESTED ON EXACT DEVICE`: **NO**)

| Partition | Stock Image Available? | Exact Version Verified? | Checksum Recorded? | Restoration Method Known? | Host Tool Available? | Dependency / Notes | Confidence |
|---|---|---|---|---|---|---|---|
| `preloader` (`mmcblk0boot0/1`) | Yes (`preloader_barley_row_wifi.bin`) | Yes (MT6768 signed) | Yes (`185a7da4...`) | SP Flash Tool (Windows) | Windows `flash_tool.exe` in pkg | `SLA_Challenge.dll` + `auth_sv5.auth` | `MEDIUM` (`NOT TESTED`) |
| `lk` (`p27`/`p45`) | Yes (`lk.img`) | Yes | Yes (`0fb755ce...`) | `fastboot` / SP Flash Tool | `fastboot` (Arch) / `flash_tool.exe` | Must preserve `lk` for fastboot | `HIGH` (`NOT TESTED`) |
| `boot` (`p28`/`p46`) | Yes (`boot.img`) | Yes (`S2003138_261010_ROW`) | Yes (`307712f0...`) | `fastboot flash boot_<slot>` | `fastboot` (Arch) | Requires unlocked bootloader | `HIGH` (`NOT TESTED`) |
| `vendor_boot` (`p29`/`p47`) | Yes (`vendor_boot.img`) | Yes (`S2003138_261010_ROW`) | Yes (`c6020f15...`) | `fastboot flash vendor_boot_<slot>` | `fastboot` (Arch) | Holds DTB + `vendor_ramdisk00/01/02` | `HIGH` (`NOT TESTED`) |
| `init_boot` (`p30`/`p48`) | No standalone file | N/A (`vendor_ramdisk02` used) | N/A | Preserved untouched on device | — | Empty/unused on stock `S2003138_261010_ROW` | `MEDIUM` |
| `dtbo` (`p31`/`p49`) | Yes (`dtbo.img`) | Yes (`S2003138_261010_ROW`) | Yes (`48acb30e...`) | `fastboot flash dtbo_<slot>` | `fastboot` (Arch) | Chained in `vbmeta` | `HIGH` (`NOT TESTED`) |
| `vbmeta` (`p8`/`p11`) | Yes (`vbmeta.img`) | Yes (`S2003138_261010_ROW`) | Yes (`3f0eeae5...`) | `fastboot flash vbmeta_<slot>` | `fastboot` (Arch) | AVB root | `HIGH` (`NOT TESTED`) |
| `vbmeta_system` / `_vendor` | Yes | Yes | Yes | `fastboot flash` | `fastboot` (Arch) | Chained AVB | `HIGH` (`NOT TESTED`) |
| `super` (`p51`) | Yes (`super.img`, `9.35 GB`) | Yes (`S2003138_261010_ROW`) | Yes (`16c98486...`) | `fastboot flash super` / SP Flash | `fastboot` (Arch) | Contains `system`, `vendor`, `vendor_dlkm`, `system_dlkm`, `odm_dlkm` | `HIGH` (`NOT TESTED`) |
| `userdata` (`p52`) | Yes (`userdata.img`, sparse) | Yes | Yes | `fastboot flash userdata` / `-w` | `fastboot` (Arch) | Target for Full Android Replacement `ext4` | `HIGH` (`NOT TESTED`) |
| `tee`/`gz`/`scp`/`spmfw`/`sspm`/`md1img` | Yes (all 6 present) | Yes | Yes | `fastboot` / SP Flash Tool | `fastboot` / `flash_tool.exe` | Keep stock untouched for Linux | `HIGH` |
