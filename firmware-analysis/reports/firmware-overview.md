# Stock Firmware Forensic Overview

**Status:** `VERIFIED` (read-only analysis of immutable `firmware/` symlink on `2026-12-13`)

## Source & Preservation
- **Symlink:** `firmware -> /home/ross/extra/TB330FU_firmware` -> `/mnt/extra/TB330FU_firmware` (`/dev/sda8`, `103G` free)
- **Files Inventoried:** `110` files (`11,569,948,925` bytes / `~10.78 GiB`)
- **Manifests:** [firmware-inventory.json](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/firmware-inventory.json), [firmware-inventory.csv](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/firmware-inventory.csv), [checksums.sha256](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/checksums.sha256)
- **Preservation:** Original `firmware/` files were read-only hashed; zero writes occurred inside `firmware/`.

## Verified Firmware Identity
- **AVB Fingerprint (`vendor_boot.img` & `dtbo.img`):** `Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys` (`VERIFIED` 1:1 match with installed tablet)
- **Kernel Version (`boot.img` & `boot-debug.img`):** `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k #1 SMP PREEMPT Sat Jan 3 21:50:53 UTC 2026` built with Android Clang `r510928` (`VERIFIED` 1:1 match with installed tablet)
- **Platform / Model (`vendor_boot` DTB):** `model = "MT6768"`, `compatible = "mediatek,MT6768"`
- **Package Completeness:** Full MediaTek SP Flash / factory image set (`boot.img`, `boot-debug.img`, `vendor_boot.img`, `vendor_boot-debug.img`, `dtbo.img`, `vbmeta*.img`, `super.img`, `vendor_dlkm.img`, `system_dlkm.img`, `odm_dlkm.img`, `lk.img`, `tee.img`, `gz.img`, `scp.img`, `spmfw.img`, `sspm.img`, `md1img.img`, `preloader_barley_row_wifi.bin`, `MT6768_Android_scatter.*`).
