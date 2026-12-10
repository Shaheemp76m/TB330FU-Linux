# Boot Chain Research — Lenovo Tab M11 (TB330FU)

**Status:** `VERIFIED` for upstream project documentation; `UNVERIFIED` on target physical device until ADB/fastboot inspection.

## MediaTek MT6768 Boot Flow (Per Upstream TB330FU Ports)

```text
MediaTek Boot ROM (BROM)
    -> Preloader
    -> LK (Little Kernel bootloader, fastboot + verified boot / AVB)
    -> boot[_a/_b] (Android boot v4: GKI Linux 6.6 Image + generic ramdisk)
       + vendor_boot[_a/_b] (Android vendor_boot v4: DTB, bootconfig, vendor ramdisk fragments)
    -> stage1 (custom BusyBox PID 1 replacing Android init_boot fragment)
    -> switch_root -> Linux /sbin/init (systemd) on userdata (p52) or SD fallback (mmcblk1p1)
```

## Key Technical Findings

1. **`vendor_boot` v4 Structure (`nevedoma-zverushka` & `tb330fu-ubuntu`):**
   - Both projects use Android `vendor_boot` v4 and replace **only** the platform `init_boot` ramdisk fragment with a custom static `init` + BusyBox `stage1.sh`, preserving DTB, bootconfig, and other vendor ramdisk fragments.
   - `nevedoma-zverushka` compresses the replacement CPIO with legacy LZ4 (`magiskboot` `lz4_legacy`) and validates round-trip integrity via `scripts/rebuild_vendor_boot.py` and `scripts/validate_vendor_boot.py`.
   - `tb330fu-ubuntu` provides a deterministic, version-free `vendor_boot` builder (`vendor-boot/build-vendor-boot.sh`) using `third_party/mkbootimg` (Apache-2.0).

2. **Root Partition Selection:**
   - Both projects locate the root filesystem by controller sysfs path (`11230000.mmc` partition `52` = `userdata`, with SD card `11240000.mmc` partition `1` as fallback) and ext4 label/UUID.
   - `nevedoma-zverushka` also reads `/sys/firmware/devicetree/base/chosen/atag,boot` (offset 8, little-endian u32 `0x8`) to branch into read-only charger mode (`/usr/libexec/tb330fu-charger`).

3. **Kernel & Module Constraints (GKI 6.6):**
   - Stock Android 15 GKI kernels enforce `CONFIG_MODVERSIONS=y` (exact symbol CRCs), `CONFIG_DEBUG_INFO_BTF_MODULES=y` (split BTF matching base `vmlinux` BTF), and `vermagic` matching.
   - `nevedoma-zverushka` documents that modules built without split BTF cause kernel panics on this device.
   - `tb330fu-ubuntu` demonstrates rebuilding `kernel/common` at the pinned commit with `kernel-config/tb330fu.config` while verifying via `scripts/kernel/crc-compare.py` that exported symbol CRCs remain unchanged so stock vendor `.ko` modules still load.

4. **Bootloader Unlock & AVB (`UNVERIFIED` on target device):**
   - `tb330fu-ubuntu` notes that flashing custom `vendor_boot`/`userdata` requires an unlocked bootloader and `vbmeta` / AVB bypass, and references `Barley-Project/lk_patch` and `mtkclient-tb330fu-carbonara` for CN/ROW LK chain and BROM recovery.
   - **Safety Note:** We have NOT checked `ro.boot.flash.locked` or `ro.boot.verifiedbootstate` on the user's tablet yet. Do not attempt unlocking or flashing until stock firmware backups and exact partition/slot state are verified.
