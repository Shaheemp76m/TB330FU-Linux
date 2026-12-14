# TB330FU Definitive Recovery Failure Decision Tree (Stage 14 — Priority 7)

**Status:** `VERIFIED FROM FIRMWARE` & `VERIFIED IN QEMU` (Stage 11 initramfs only) / `NOT TESTED ON PHYSICAL DEVICE`

| # | Scenario | Functional Components | Available Interfaces | Required Stock Images | Officially Supported? | Auth Required? | Procedure Documented? | Verified / Tested? |
|---|---|---|---|---|---|---|---|---|
| 1 | **Linux rootfs corruption** (`userdata` `p52`) | `preloader`, `lk`, `boot`, `vendor_boot`, `stage1` | `stage1` Emergency Shell + `lk` `fastboot` | `userdata.img` (to restore Android) or re-image `ext4` | Fastboot / Software Fix | Unlocked `fastboot` or Lenovo Rescue | Yes (`stage1` in QEMU) | `VERIFIED IN QEMU` / Device `NOT TESTED` |
| 2 | **Invalid Linux initramfs** (`vendor_boot` `frag[2]`) | `preloader`, `lk`, `boot` | `lk` `fastboot`, BROM | `vendor_boot.img` (`c6020f15...`) | Yes (signed stock) | Unlocked `fastboot` or DAA/SLA BROM | Partial (scatter `.t` encrypted) | `NOT VERIFIED` / `NOT TESTED` |
| 3 | **Invalid Linux kernel** (`boot`) | `preloader`, `lk` | `lk` `fastboot`, BROM | `boot.img` (`307712f0...`) | Yes (signed stock) | Unlocked `fastboot` or DAA/SLA BROM | Partial | `NOT VERIFIED` / `NOT TESTED` |
| 4 | **Invalid `vendor_boot`** | `preloader`, `lk` | `lk` `fastboot`, BROM | `vendor_boot.img` | Yes (signed stock) | Unlocked `fastboot` or DAA/SLA BROM | Partial | `NOT VERIFIED` / `NOT TESTED` |
| 5 | **AVB verification failure** | `preloader`, `lk` (orange/red) | `lk` `fastboot`, BROM | `vbmeta*`, `boot`, `vendor_boot`, `dtbo` | Yes (signed stock) | Unlocked `fastboot` or DAA/SLA BROM | Partial | `NOT VERIFIED` / `NOT TESTED` |
| 6 | **`lk` bootloader damage** | `preloader`, `BROM` | **BROM / Preloader USB ONLY** (`fastboot` LOST) | Full SP Flash pkg (`lk.img`, etc.) | Service/Rescue only | `DAA` + `SLA` (`auth_sv5.auth`, `SLA_Challenge.dll`) | Incomplete (`MT6768_Android_scatter.txt` missing) | `NOT VERIFIED` / `NOT TESTED` |
| 7 | **Preloader failure** | **SoC BROM (`PID 0003`) ONLY** | `BromUSB` ONLY | `preloader_barley_row_wifi.bin` + full pkg | Service/Rescue only | `DAA` + `SLA` | Incomplete | `NOT VERIFIED` / `NOT TESTED` |
| 8 | **BROM-only access** | SoC BROM | `BromUSB` (`VID 0E8D PID 0003`) | Full SP Flash pkg | Service/Rescue only | `DAA` + `SLA` | Incomplete | `NOT VERIFIED` / `NOT TESTED` |
| 9 | **GPT / partition metadata damage** | BROM (if accessible) | `BromUSB` + SP Flash (`FormatAll`) | Full SP Flash pkg + scatter | Service only (**HIGH RISK** to `nvram`/`persist`) | `DAA` + `SLA` | **NO** (scatter exclusions `UNKNOWN`) | `NOT VERIFIED` / `NOT TESTED` |
| 10 | **Loss of normal USB recovery** | Hardware power-cycle / BROM | Physical button / BROM (if accessible) | Full SP Flash pkg | Hardware-dependent | `DAA` + `SLA` + Windows VCOM drivers | Incomplete | `NOT VERIFIED` / `NOT TESTED` |
