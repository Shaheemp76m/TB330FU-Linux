# TB330FU `vendor_boot.img` v4 Binary Structure & `vendor_ramdisk02` Analysis (Stage 12D)

**Status:** `VERIFIED FROM FIRMWARE` (parsed directly from `firmware-analysis/working-copies/vendor_boot.img`, SHA-256 `c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8`)

---

## 1. Exact Binary Header (`vendor_boot_img_hdr_v4`, `2,128` Bytes)

| Field | Value | Notes |
|---|---|---|
| `magic` | `VNDRBOOT` | 8-byte magic |
| `header_version` | `4` | Android 13–15 Vendor Boot v4 |
| `page_size` | `4096` (`0x1000`) | All sections page-aligned |
| `kernel_addr` | `0x40080000` | ARM64 Image load address |
| `ramdisk_addr` | `0x47c80000` | Concatenated ramdisk load address |
| `tags_addr` / `dtb_addr` | `0x4bc80000` | `MT6768` DTB load address |
| `header_size` | `2128` | Zero-padded to `4096` |
| `vendor_ramdisk_size` | `27,586,716` | Total concatenated fragment bytes |
| `dtb_size` | `156,675` | `64`-byte prefix + `156,611`-byte FDT |
| `vendor_ramdisk_table_size` | `324` | `3 × 108`-byte entries |
| `vendor_ramdisk_table_entry_num` | `3` | Ordered fragments `0, 1, 2` |
| `bootconfig_size` | `0` | Unused in stock `S2003138_261010_ROW` |
| `cmdline` | `bootopt=64S3,32N2,64N2` | MediaTek bootopt flags |

---

## 2. Fragment Analysis & Origin of `vendor_ramdisk02` Finding

| Index | Name | Type | Offset (B) | Size (B) | Origin & Purpose | Safe to Replace? |
|---|---|---|---:|---:|---|---|
| `0` | `""` | `1` (`PLATFORM`) | `0` | `7,081,946` | MediaTek `vendor_ramdisk00`: `171` `.ko` modules, `modules.load`, `fstab.mt6768` | **NO** — preserve untouched |
| `1` | `recovery` | `2` (`RECOVERY`) | `7,081,946` | `17,732,269` | Stock Android recovery (`495` entries, `fastbootd`) | **NO** — preserve for recovery |
| `2` | `init_boot` | `1` (`PLATFORM`) | `24,814,215` | `2,772,501` | Generic Android `init_boot`: `/init`, `snapuserd`, `build.prop` | **YES** — replace with Stage 11 `stage1.cpio.lz4` |

**Why `vendor_ramdisk02` (`init_boot`) is the exact swap target:**
1. Stock `TB330FU` has **no** standalone `init_boot.img` in the factory firmware (`S2003138_261010_ROW`); Android's first-stage `/init` is delivered via `vendor_ramdisk02` (`type=1` `PLATFORM`).
2. Replacing **only** `vendor_ramdisk02` (preserving `vendor_ramdisk00` and `vendor_ramdisk01` order, types, and names) gives the kernel `/init` + `/bin/busybox` + `/etc/stage1.sh` from Stage 11 while retaining all `171` MediaTek early-boot `.ko` modules and stock recovery.
3. Validated in `upstream/nevedoma-zverushka` and `upstream/tb330fu-ubuntu` as well as our offline repacker (`scripts/repack-vendor-boot-v4.py`).
