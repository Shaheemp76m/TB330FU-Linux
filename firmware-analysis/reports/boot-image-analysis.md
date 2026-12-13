# Boot & Vendor Boot Image Analysis

**Status:** `VERIFIED` (unpacked verified working copies in `firmware-analysis/extracted/`)

## Verified Image Checksums (SHA-256)

| Image | Size | SHA-256 | Header / AVB |
|---|---|---|---|
| `boot.img` | `32 MiB` | `307712f01e782f53c1ccb815ad3d34a32e39b47a548c7a845ea2d236326b1325` | Boot v4 (`ramdisk=0`), AVB `SHA256_RSA4096`, rollback `0` |
| `boot-debug.img` | `32 MiB` | `71326ba9f7e0b5d2638558c96fb11f0b627cef8fdffa1b55ec6f1e2223552192` | Boot v4 (`ramdisk=3022350`) |
| `vendor_boot.img` | `64 MiB` | `c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8` | Vendor Boot v4, AVB `NONE` (chained in `vbmeta`), rollback `0` |
| `vendor_boot-debug.img` | `27 MiB` | `c1677a49f335b87dda23c600b2f288e3e705d53941adcb70745acc22e3cfa9a5` | Vendor Boot v4 |
| `dtbo.img` | `8 MiB` | `48acb30e2c062ca7aa67676a894d2913b8d831aac941158af70028e3fca7c981` | AVB `NONE` (chained in `vbmeta`), rollback `0` |
| `vbmeta.img` | `12 KiB` | `3f0eeae555d47f7c691eaf7669cba6c443abf0ad3b2b4fef711d4d46e59b72cc` | AVB `SHA256_RSA4096`, chains `boot`, `vbmeta_system`, `vbmeta_vendor` |

## `vendor_boot.img` v4 Structure
- **Page size:** `0x1000` (`4096`)
- **Kernel load:** `0x40080000`, **Ramdisk load:** `0x47c80000`, **Tags/DTB load:** `0x4bc80000`
- **Vendor cmdline:** `bootopt=64S3,32N2,64N2`
- **DTB:** `156,675` bytes (`64`-byte prefix + `156,611`-byte FDT `MT6768`)
- **DTB `chosen/bootargs`:** `console=tty0 root=/dev/ram vmalloc=400M swiotlb=noforce 8250.nr_uarts=2 cgroup.memory=nosocket,nokmem firmware_class.path=/vendor/firmware loop.max_part=7 log_buf_len=2m initcall_debug=1 transparent_hugepage=never`
- **Vendor Ramdisk Table (3 LZ4-legacy fragments):**
  1. `vendor_ramdisk00` (`type=0x1 PLATFORM`, `name=""`, `7,081,946` B): `/first_stage_ramdisk/fstab.mt6768`, `/lib/modules/*.ko`, `modules.load` (`151` entries), `modules.load.recovery` (`165` entries).
  2. `vendor_ramdisk01` (`type=0x2 RECOVERY`, `name="recovery"`, `17,732,269` B): stock Android recovery ramdisk.
  3. `vendor_ramdisk02` (`type=0x1 PLATFORM`, `name="init_boot"`, `2,772,501` B): Android first-stage `init`, `snapuserd`, `build.prop`.

## Engineering Significance
- Replacing **only** `vendor_ramdisk02` (`init_boot`) in a working copy of `vendor_boot` preserves all stock MediaTek `.ko` modules (`vendor_ramdisk00`), the DTB (`MT6768`), and stock recovery (`vendor_ramdisk01`).
- `fstab.mt6768` explicitly confirms `/devices/platform/11240000.mmc*` (`sdcard1`), supporting microSD storage discovery for dual-boot investigation.
