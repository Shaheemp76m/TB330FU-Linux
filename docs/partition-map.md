# Partition Map — Lenovo Tab M11 (TB330FU)

**Status:** `VERIFIED` via `adb shell ls -l /dev/block/by-name/` on 2026-12-10.

## Key Boot, Firmware, and Linux-Target Partitions

| Name | Block Device (Slot A / Common) | Block Device (Slot B) | Role / Notes |
|---|---|---|---|
| `preloader` | `/dev/block/mmcblk0boot0` | `/dev/block/mmcblk0boot1` | MediaTek early preloader |
| `lk` | `/dev/block/mmcblk0p27` | `/dev/block/mmcblk0p45` | Little Kernel bootloader (`bootloader1`/`2`) |
| `boot` | `/dev/block/mmcblk0p28` | `/dev/block/mmcblk0p46` | Android boot image (GKI kernel `6.6.118-android15-8`) |
| `vendor_boot` | `/dev/block/mmcblk0p29` | `/dev/block/mmcblk0p47` | Vendor boot v4 (DTB, bootconfig, vendor ramdisk / stage1 target) |
| `init_boot` | `/dev/block/mmcblk0p30` | `/dev/block/mmcblk0p48` | Generic Android init_boot |
| `dtbo` | `/dev/block/mmcblk0p31` | `/dev/block/mmcblk0p49` | Device Tree Blob Overlays |
| `vbmeta` | `/dev/block/mmcblk0p8` | `/dev/block/mmcblk0p11` | Android Verified Boot metadata |
| `vbmeta_system` | `/dev/block/mmcblk0p9` | `/dev/block/mmcblk0p12` | System AVB metadata |
| `vbmeta_vendor` | `/dev/block/mmcblk0p10` | `/dev/block/mmcblk0p13` | Vendor AVB metadata |
| `tee` | `/dev/block/mmcblk0p32` | `/dev/block/mmcblk0p50` | Trusted Execution Environment |
| `gz` | `/dev/block/mmcblk0p26` | `/dev/block/mmcblk0p44` | GenieZone hypervisor |
| `scp` | `/dev/block/mmcblk0p24` | `/dev/block/mmcblk0p42` | System Companion Processor |
| `spmfw` | `/dev/block/mmcblk0p23` | `/dev/block/mmcblk0p41` | System Power Manager firmware |
| `sspm` | `/dev/block/mmcblk0p25` | `/dev/block/mmcblk0p43` | Secure System Power Manager |
| `md1img` | `/dev/block/mmcblk0p22` | `/dev/block/mmcblk0p40` | Modem/CONNSYS image |
| `expdb` | `/dev/block/mmcblk0p6` | — | LK `kedump` kernel panic log partition |
| `nvcfg` / `nvdata` / `nvram` | `p16` / `p17` / `p36` | — | Factory calibration / NVRAM (never erase) |
| `protect1` / `protect2` / `persist` | `p19` / `p20` / `p18` | — | Persistent factory/DRM data (never erase) |
| `super` | `/dev/block/mmcblk0p51` | — | Android dynamic partitions (`system`, `vendor`, `product`) |
| `userdata` | `/dev/block/mmcblk0p52` | — | Android `/data` (target for Linux rootfs in upstream ports) |
| `otp` / `flashinfo` | `p53` / `p54` | — | eMMC OTP / flash info |
