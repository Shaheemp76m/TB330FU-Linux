# Stage 16 — Pre-Installation Audit & Physical Device Readiness

**Date:** `2026-12-14`  
**Base Commit:** `f84f13a` (`master`, local, unpushed)  
**Scope:** Strictly non-destructive audit of release artifacts, tablet boot/partition state, and installation readiness.

---

## 1. Release Artifacts Audit (`build/release/SHA256SUMS`)

| Artifact | Path | Size | Partition Ceiling | SHA-256 (prefix) | Status |
|---|---|---:|---:|---|---|
| Kernel `Image` | `build/tb330fu-kernel/arch/arm64/boot/Image` | `35 MiB` | (packed in `boot.img`) | `d0d372f3...` | `VERIFIED ON HOST` |
| Kernel `vmlinux.symvers` | `build/tb330fu-kernel/vmlinux.symvers` | `985 KiB` | — | `2db5f37a...` | `VERIFIED ON HOST` (`0` broken imports) |
| Android `boot.img` v4 | `build/tb330fu-boot/boot.img` | `14,819,328` B | `33,554,432` B (`32 MiB`) | `416c59b0...` | `VERIFIED ON HOST` |
| Stage-1 Initramfs | `build/boot/stage1.cpio.lz4` | `1,755,614` B | (packed in `vendor_boot`) | `abf99b3d...` | `VERIFIED IN QEMU` |
| `vendor_boot` v4 | `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` | `26,738,688` B | `67,108,864` B (`64 MiB`) | `c9fb1b7c...` | `VERIFIED ON HOST` |
| Arch ARM Rootfs | `build/archarm-rootfs.ext4` | `2,684,354,560` B (`2.5 GiB`) | `48,667,492,352` B (`45.32 GiB` `userdata`) | `2cc494cc...` | `VERIFIED ON HOST` (`e2fsck -fn` clean) |

---

## 2. Critical Pre-Installation Inconsistencies Found

1. **BOOT-BLOCKER (`HIGH`): Stock DTB `chosen/bootargs` sets `root=/dev/ram`:**
   - **Evidence:** `firmware-analysis/reports/boot-image-analysis.md` (`chosen/bootargs`: `console=tty0 root=/dev/ram ... firmware_class.path=/vendor/firmware ...`). `vendor_boot-tb330fu-linux.img` currently has `cmdline = "bootopt=64S3,32N2,64N2"` (`bootconfig = 0`).
   - **Impact:** In `boot/stage1.sh`, `cmdline_param root` will read `root=/dev/ram`, fail `find_sysfs_block_node "ram"` (`ERR_ROOT_NOT_FOUND`), and drop to Emergency Recovery instead of mounting `mmcblk0p52` / `UUID=7b330f01-a111-4000-8000-000000000001`.
   - **Smallest Corrective Action:** Update `boot/stage1.sh` to ignore `root=/dev/ram` (treat it as `auto` fallback to `11230000.mmc` p52 / `UUID=7b330f01-...`), OR append `root=UUID=7b330f01-a111-4000-8000-000000000001` via `vendor_boot` `bootconfig`/`cmdline`. **`[RESOLVED ON HOST]`**
2. **FIRMWARE PATH MISMATCH (`HIGH`): `firmware_class.path=/vendor/firmware`:**
   - **Evidence:** Stock DTB `chosen/bootargs` sets `firmware_class.path=/vendor/firmware`, while `build/archarm-rootfs` installs the `26` blobs in `/usr/lib/firmware/`.
   - **Smallest Corrective Action:** Add a symlink `/vendor/firmware -> /usr/lib/firmware` inside `scripts/build-archarm-rootfs.sh`. **`[RESOLVED ON HOST]`**
3. **ROOTFS `/etc/fstab` IS EMPTY (`MEDIUM`):**
   - **Evidence:** `build/archarm-rootfs/etc/fstab` has only comments.
   - **Smallest Corrective Action:** Write `UUID=7b330f01-a111-4000-8000-000000000001 / ext4 rw,noatime 0 1` to `/etc/fstab` in `build-archarm-rootfs.sh`. **`[RESOLVED ON HOST]`**
4. **SERIAL CONSOLE & MODULE COUNT (`LOW`):**
   - `serial-getty@ttyAMA0.service` targets QEMU; physical MT6768 uses `getty@tty1.service` (already enabled) + `ttyS0` if UART is wired.
   - `build/archarm-rootfs/usr/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/vendor/` contains **`326`** unique `.ko` files (`18` overlapping names between `vendor_ramdisk00` and `vendor_dlkm` resolved cleanly to `vendor_dlkm` versions).

---

## 3. Stage 16 Readiness Assessment

| Category | Status | Evidence / Blocker |
|---|---|---|
| **HOST BUILD** | **`COMPLETE`** | Kernel `Image`, `stage1.cpio.lz4`, `archarm-rootfs.ext4`, `boot.img`, `vendor_boot` built (`f84f13a`) |
| **RELEASE ARTIFACTS** | **`VERIFIED`** | `build/release/SHA256SUMS` + `e2fsck -fn` + `unpack_bootimg` passed |
| **KERNEL INTEGRATION** | **`STATICALLY VERIFIED`** | `0` broken imports across `344` vendor `.ko`s & `11/11` priority drivers (`audit-driver-integration.py`) |
| **PHYSICAL HARDWARE COMPATIBILITY** | **`PARTIAL`** | Hardware/drivers identified via live ADB; zero physical Linux runtime validation |
| **BOOTLOADER READINESS** | **`BLOCKED`** | Locked (`ro.boot.flash.locked=1`, `unlocked: no`); `unlock_ability = 16777216` with OEM unlocking ON (`fastboot flashing unlock` untested & unapproved) |
| **RECOVERY READINESS** | **`UNKNOWN` (Level 1)** | Software Fix identified `TB330FU` & `17.0.502_ST_261010.zip` (`USER-OBSERVED`); actual restoration of an unbootable device `NOT TESTED`; SP Flash `FormatAll` unsafe/unverified |
| **INSTALLATION PLAN** | **`BLOCKED`** | Blocked by DTB `root=/dev/ram` + `/vendor/firmware` fixes, locked bootloader, and unverified recovery |
| **PHYSICAL LINUX BOOT** | **`NOT TESTED`** | No physical Linux boot attempted |
