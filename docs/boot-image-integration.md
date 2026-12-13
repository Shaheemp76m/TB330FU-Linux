# TB330FU-Linux Boot Image & Initramfs Integration (Stage 11I)

**Status:** `VERIFIED ON HOST` (`boot.img` v4 packaging & extraction) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Android 15 Boot v4 Split Architecture

Stock `TB330FU` uses Android Boot Image v4 across two partitions:
1. **`boot.img` (`32 MiB` max):** `header_version=4`, `ramdisk_size=0`, `gzip -9` compressed `Image`, empty cmdline.
   - Our host packager [pack-tb330fu-boot.sh](file:///home/ross/projects/TB330FU-Linux/scripts/pack-tb330fu-boot.sh) builds `build/tb330fu-boot/boot.img` (`14,819,328` bytes) from `build/tb330fu-kernel/arch/arm64/boot/Image`, and [validate-tb330fu-boot.sh](file:///home/ross/projects/TB330FU-Linux/tests/validate-tb330fu-boot.sh) verifies `ANDROID!` magic, header v4, `ramdisk size: 0`, and byte-for-byte SHA-256 parity (`d0d372f3243a7e90b1226760a33026bb1f02afc1d23540a11ffb6b7e7495dd23`).
2. **`vendor_boot.img` (`64 MiB` max):** `header_version=4`, page size `4096`, kernel/ramdisk/dtb load addresses (`0x40080000`/`0x47c80000`/`0x4bc80000`), DTB (`MT6768`), and 3 LZ4-legacy vendor ramdisk fragments:
   - `vendor_ramdisk00` (`PLATFORM`, `""`): stock `/lib/modules/*.ko` (`171` modules)
   - `vendor_ramdisk01` (`RECOVERY`, `"recovery"`): stock Android recovery
   - `vendor_ramdisk02` (`PLATFORM`, `"init_boot"`): Android first-stage `init` — **this is the fragment our `stage1.cpio.lz4` is designed to replace in a future working copy**, preserving `vendor_ramdisk00` `.ko`s and `MT6768` DTB.

## 2. Artifact Separation

- `build/tb330fu-kernel/` — CRC-preserving `6.6.118` kernel (`Image`, `vmlinux.symvers`)
- `build/boot/` — `stage1.cpio` / `stage1.cpio.lz4` initramfs
- `build/archarm-rootfs.ext4` — Arch Linux ARM `aarch64` + `systemd` PID 1 rootfs
- `build/tb330fu-boot/` — Packaged `boot.img` v4 (`Image.gz` + `checksums.sha256`)
- `build/tests/` — Disposable QEMU and validation images
