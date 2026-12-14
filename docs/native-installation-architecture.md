# TB330FU-Linux Native Full-Replacement Installation Architecture (Stage 12H)

**Status:** `PROPOSED` (conceptual design; **no physical repartitioning or flashing performed**)

---

## 1. Partition Preservation vs. Replacement Matrix

| Partition(s) | Action under Full Replacement | Rationale |
|---|---|---|
| `preloader` (`mmcblk0boot0/1`), `lk`, `tee`, `gz`, `scp`, `spmfw`, `sspm`, `md1img`, `dtbo` | **PRESERVE STOCK** | MediaTek SoC initialization, TrustZone, power/companion processors, and `lk` fastboot depend on them |
| `nvcfg`, `nvdata`, `nvram`, `protect1`, `protect2`, `persist`, `otp`, `proinfo` | **NEVER ERASE / PRESERVE** | Unique factory calibration, Wi-Fi/BT MAC addresses, and hardware identifiers |
| `boot` (`p28`/`p46`) | **REPLACE** | Custom CRC-preserving `6.6.118` Linux `Image` (`boot.img` v4) |
| `vendor_boot` (`p29`/`p47`) | **REPLACE `frag[2]` ONLY** | Keep `vendor_ramdisk00` (`.ko`s) & `vendor_ramdisk01` (`recovery`), swap `vendor_ramdisk02` (`init_boot`) with `stage1.cpio.lz4` |
| `userdata` (`p52`, ~50+ GB) | **REFORMAT AS `ext4`** | Replaces Android `f2fs` + AES-256 `inlinecrypt` (unmountable by Arch Linux) with native Arch Linux ARM `aarch64` `ext4` rootfs |
| `super` (`p51`, `9.35 GB`) | **PRESERVE INITIALLY / OPTIONAL LATER** | Keep intact during initial Linux bring-up for easy Android restoration; can be reclaimed later only if verified safe |

---

## 2. Filesystem & Layout (`ext4` on `mmcblk0p52`)

- **Why `ext4` over `f2fs`:** Built-in `CONFIG_EXT4_FS=y`, BusyBox `blkid` / `stage1` compatibility, mature `e2fsck` recovery, and `mke2fs -d` offline image generation.
- **Directory Budget (~50+ GB):** `/` Arch Linux ARM base + `systemd` + `/lib/modules` + `/lib/firmware` (`2.5–4.0 GiB`), `/var/cache/pacman/pkg` (`1–2 GiB` cap), `/var/log/journal` (`128 MiB` cap), `/var/lib/tb330fu-update/backups` (`512 MiB`), `/home/tb330fu` (`~40+ GiB`).
- **External Storage:** microSD (`11240000.mmc` `mmcblk1p1`) & USB mass storage used for backups, staging, and offline recovery media.
