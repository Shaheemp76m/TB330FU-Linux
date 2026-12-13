# TB330FU-Linux Storage & Filesystem Architecture (Stage 11J)

**Status:** `PROPOSED` (future Full Android Replacement layout; **no repartitioning performed**)

---

## 1. Stock Partition Constraints

- Stock `userdata` (`mmcblk0p52`) uses Android `f2fs` with AES-256 `inlinecrypt` metadata encryption — **not** directly mountable by Arch Linux ARM userspace.
- Full Android Replacement on internal eMMC (`64 GB` / `mmcblk0`) will reformat `userdata` (`mmcblk0p52`, ~50+ GB) as standard Linux `ext4` (no inlinecrypt), preserving MediaTek preloader, `lk`, `dtbo`, `vbmeta`, and `vendor_boot`/`boot` partition boundaries.

## 2. Filesystem Selection: `ext4`

| Criterion | `ext4` (Selected) | `f2fs` |
|---|---|---|
| BusyBox stage1 initramfs support | Built-in (`kernel/stock.config` `CONFIG_EXT4_FS=y`, `blkid`) | Requires `f2fs-tools` / extra module |
| Offline repair & host creation | `mke2fs -d`, `e2fsck`, `resize2fs` | More complex host tooling |
| Reliability across unexpected power loss | Mature journaling (`ordered` data mode) | Sensitive to abrupt power loss without clean checkpoint |

## 3. Target Directory & Capacity Budget (50+ GB `mmcblk0p52`)

- `/` (`ext4` rootfs: Arch ARM base, `systemd`, `pacman`, `/lib/modules`, `/lib/firmware`): ~`2.5–4.0 GiB`
- `/var/cache/pacman/pkg`: capped (`1–2 GiB` via `paccache`)
- `/var/log/journal`: capped (`SystemMaxUse=128M` recommended)
- `/var/lib/tb330fu-update/backups`: ~`512 MiB` staging/rollback budget
- `/home/tb330fu`: remaining `~40+ GiB` user data
- External microSD (`11240000.mmc` `mmcblk1p1`) & USB mass storage: optional secondary data & offline recovery media.
