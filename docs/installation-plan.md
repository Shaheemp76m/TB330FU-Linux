# TB330FU-Linux Proposed Full-Replacement Installation Plan (Stage 16)

**Status:** `BLOCKED` (Pre-installation audit fixes + bootloader unlock + recovery verification required; **DO NOT EXECUTE**)

1. **Pre-Installation Device State Checks (Read-Only):**
   - `adb devices -l`, `getprop ro.build.display.id` (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`), `fastboot getvar current-slot` (`a`), `fastboot getvar unlocked`.
2. **Bootloader Prerequisites (`BLOCKED`):**
   - Unlock bootloader (`ro.boot.flash.locked=0`) — **irreversible data wipe of `userdata`**, currently `BLOCKED` pending explicit approval & recovery confidence.
3. **Host Tools Required:** `fastboot` (`37.0.0p1`), `sha256sum`, `e2fsck`, `resize2fs`.
4. **Required Images & Target Partitions:**
   - `build/tb330fu-boot/boot.img` (`14.1 MiB`) → `boot_a` (`32 MiB`, `mmcblk0p28`) — **Reversible:** yes, by flashing stock `boot.img` (`307712f0...`).
   - `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`25.5 MiB`) → `vendor_boot_a` (`64 MiB`, `mmcblk0p29`) — **Reversible:** yes, by flashing stock `vendor_boot.img` (`c6020f15...`).
   - `build/archarm-rootfs.ext4` (`2.5 GiB`, `UUID=7b330f01-a111-4000-8000-000000000001`) → `userdata` (`45.32 GiB`, `mmcblk0p52`) — **Reversible:** yes for OS via stock `userdata.img` + `super.img`, **irreversible** for Android user data.
   - **Never Touch:** `preloader`, `lk`, `tee`, `gz`, `scp`, `spmfw`, `sspm`, `md1img`, `dtbo`, `nvram`, `nvcfg`, `nvdata`, `persist`, `proinfo`, `protect1/2`.
5. **Pre-Flash Code Fixes Required First:**
   - Update `boot/stage1.sh` so DTB `root=/dev/ram` does not override auto-discovery of `mmcblk0p52` / `UUID=7b330f01-...`.
   - Symlink `/vendor/firmware -> /usr/lib/firmware` and populate `/etc/fstab` in `scripts/build-archarm-rootfs.sh`.
6. **Expected First-Boot & Validation Sequence:**
   - `lk` loads `boot_a` + `vendor_boot_a` (`frag[0]+frag[2]`) → `stage1` loads `vendor_ramdisk00` `.ko`s → mounts `mmcblk0p52` (`ext4`) → `switch_root` → `systemd` PID 1 → `getty@tty1` + `tb330fu-usb-ncm` (`usb0` `192.168.7.2/24`) → host `ssh tb330fu@192.168.7.2` → run `tb330fu-hwtest --level native`.
