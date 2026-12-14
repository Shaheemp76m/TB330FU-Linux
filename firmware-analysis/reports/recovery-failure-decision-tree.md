# TB330FU Recovery Failure Decision Tree (Stage 13 §9)

**Status:** `VERIFIED FROM FIRMWARE` & `VERIFIED IN QEMU` (for Stage 11 initramfs) / `NOT TESTED ON PHYSICAL DEVICE`

| Scenario | Bootloader (`lk`) Intact? | Accessible Recovery Layers | Stock Images Needed | Classification |
|---|---|---|---|---|
| **A. Linux rootfs failure** (`userdata` `p52`) | Yes | Stage 11 initramfs Emergency Recovery + `lk` `fastboot` | `userdata.img` (if returning to Android) or re-image Linux `ext4` | `RECOVERY PATH KNOWN` (QEMU verified; device `NOT TESTED`) |
| **B. Invalid Linux initramfs** (`vendor_boot` `frag[2]`) | Yes | `lk` `fastboot` (if unlocked) + BROM/SP Flash Tool | `vendor_boot.img` (`c6020f15...`) | `RECOVERY PATH PARTIALLY KNOWN` (requires unlocked `fastboot` or Windows BROM) |
| **C. Invalid Linux kernel** (`boot`) | Yes | `lk` `fastboot` (if unlocked) + BROM/SP Flash Tool | `boot.img` (`307712f0...`) | `RECOVERY PATH PARTIALLY KNOWN` |
| **D. Invalid `vendor_boot`** | Yes | `lk` `fastboot` (if unlocked) + BROM/SP Flash Tool | `vendor_boot.img` (`c6020f15...`) | `RECOVERY PATH PARTIALLY KNOWN` |
| **E. AVB verification failure** | Yes (`lk` reports orange/red) | `lk` `fastboot` + BROM/SP Flash Tool | `vbmeta.img`, `vbmeta_system.img`, `vbmeta_vendor.img`, `boot.img`, `vendor_boot.img`, `dtbo.img` | `RECOVERY PATH PARTIALLY KNOWN` |
| **F. Bootloader (`lk`) inaccessible** | **No** | MediaTek **BROM / Preloader** (`BromUSB` PID `0003`/`2000`) | Full SP Flash package (`preloader`, `lk`, `tee`, `gz`, `scp`, `spmfw`, `sspm`, `boot`, `vendor_boot`, `dtbo`, `vbmeta*`, `super`, `userdata`) | `RECOVERY PATH PARTIALLY KNOWN` (`flash_tool.exe` + `SLA_Challenge.dll` + `MT6768_Android_scatter.t` `NOT TESTED` on Windows) |
| **G. Damaged partition metadata (GPT)** | Likely No | MediaTek **BROM** + Windows SP Flash Tool (`FormatAll` / `FIRMWARE_UPGRADE`) | Full SP Flash package + scatter | `RECOVERY PATH PARTIALLY KNOWN` (high risk: must **never** erase `nvram`/`nvcfg`/`nvdata`/`persist`) |
