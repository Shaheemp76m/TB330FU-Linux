# TB330FU `vendor_boot.img` v4 Deep Analysis (Stage 8B — Priority 3)

**Status:** `VERIFIED FROM FIRMWARE` (analyzed from SHA-256 verified copy `firmware-analysis/working-copies/vendor_boot.img`)  
**SHA-256:** `c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8`

---

## 1. Android Vendor Boot Header v4 Metadata

Verified via `unpack_bootimg` and `avbtool info_image`:

| Field | Value |
|---|---|
| Magic | `VNDRBOOT` |
| Vendor Boot Header Version | `4` |
| Header Size | `2128` bytes |
| Page Size | `0x1000` (`4096` bytes) |
| Kernel Load Address | `0x40080000` |
| Ramdisk Load Address | `0x47c80000` |
| Kernel Tags / DTB Load Address | `0x4bc80000` |
| DTB Size | `156,675` bytes (`64`-byte prefix + `156,611`-byte FDT) |
| Vendor Ramdisk Total Size | `27,586,716` bytes |
| Vendor Command Line | `bootopt=64S3,32N2,64N2` |
| Vendor Bootconfig Size | `0` bytes |
| AVB Original Size | `27,758,592` bytes (padded to `67,108,864` / `64 MiB`), chained to `vbmeta` |
| AVB Build Fingerprint | `Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys` |

---

## 2. Vendor Ramdisk Fragment Table

`vendor_boot` v4 contains three LZ4-legacy compressed CPIO fragments concatenated sequentially:

| Fragment | Name | Type | Offset (B) | Size (B) | Role |
|---|---|---|---:|---:|---|
| `vendor_ramdisk00` | `""` (empty) | `0x1` (`PLATFORM`) | `0` | `7,081,946` | MediaTek early-boot `.ko` modules (`171`), `modules.load` (`151`), `modules.load.recovery` (`165`), `first_stage_ramdisk/fstab.mt6768` |
| `vendor_ramdisk01` | `recovery` | `0x2` (`RECOVERY`) | `7,081,946` | `17,732,269` | Android recovery userspace (`495` entries: `init`, `init.recovery.mt6768.rc`, `init.recovery.mt8786.rc`, `fastbootd` resources) |
| `vendor_ramdisk02` | `init_boot` | `0x1` (`PLATFORM`) | `24,814,215` | `2,772,501` | Generic Android `init_boot`: `/init`, `/system/bin/snapuserd_ramdisk`, `snapuserd.rc`, `/system/etc/ramdisk/build.prop` (`S2003138_261010_ROW`) |

---

## 3. Boot Sequence & Fragment Concatenation

1. MediaTek Little Kernel (`lk.img`) loads `boot` (`GKI 6.6.118`) and `vendor_boot` v4 from slot `_a` (`mmcblk0p28`/`p29`).
2. On **Normal Boot**, `lk` selects all `type=0x1` (`PLATFORM`) fragments (`vendor_ramdisk00` + `vendor_ramdisk02`), ignoring `type=0x2` (`recovery`). Because Linux unpacks concatenated CPIOs into the same rootfs `rootfs`/`tmpfs`, the kernel receives:
   - `/init` from `vendor_ramdisk02` (`init_boot`)
   - `/lib/modules/*.ko` and `/first_stage_ramdisk/fstab.mt6768` from `vendor_ramdisk00`.
3. On **Recovery Boot** (via `misc` BCB or recovery key `mediatek,kpd-hw-recovery-key`), `lk` includes `vendor_ramdisk01` (`type=0x2`) alongside `vendor_ramdisk00`, supplying recovery UI and `fastbootd` (plus touchscreen `himax_mmi.ko` / `nvt_36523n.ko` from `vendor_ramdisk00`'s `modules.load.recovery`).
4. Both upstream ports (`nevedoma-zverushka` and `tb330fu-ubuntu`) exploit this v4 table cleanly by **replacing only `vendor_ramdisk02` (`init_boot`)** with a BusyBox `stage1` CPIO while keeping `vendor_ramdisk00` (MediaTek modules) and `vendor_ramdisk01` (stock recovery) intact.

---

## 4. Early-Boot Requirements Before Main Root Mount

Verified from `vendor_ramdisk00/lib/modules/modules.load` and `fstab.mt6768`:
- **Storage path:** `clk-common.ko` -> `clk-mt6768.ko` -> `pinctrl-mtk-v2.ko` -> `pinctrl-mt6768.ko` -> `mtk-pmic-wrap.ko` -> `mtk-scpsys-mt6768.ko` -> `cqhci.ko` / `rpmb-mtk.ko` / `mtk-mmc.ko` (drives both `11230000.mmc` eMMC and `11240000.mmc` microSD).
- **Important finding (`userdata` encryption):** `fstab.mt6768` mounts `/dev/block/by-name/userdata` with `fileencryption=aes-256-xts:aes-256-cts:v2,keydirectory=/metadata/vold/metadata_encryption`. Therefore, a native Linux rootfs cannot coexist inside Android's encrypted `userdata` filesystem; upstream ports either **reformat `userdata`** (destructive to Android) or use **microSD (`11240000.mmc`)** to preserve Android.
