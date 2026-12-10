# ADR-0002: `vendor_boot` v4, `stage1` Init, and Userspace `/dev` Management (`devd`)

**Status:** `PROPOSED` (inspected from upstream `nevedoma-zverushka` and `tb330fu-ubuntu`; `NOT TESTED` on target hardware)
**Date:** `2026-12-10`

## 1. Problem
Design the early-boot (`vendor_boot` v4) handoff from the stock Android 15 GKI `6.6.118` kernel to a native ARM64 Linux `systemd` root filesystem on the Lenovo Tab M11 (`TB330FU`), without modifying the stock `boot` image's kernel or assuming `devtmpfs` is enabled.

## 2. Key Technical Constraints (Verified From Upstream & `kernel/stock.config`)
1. **No `devtmpfs` in Stock GKI Kernel:**
   - `nevedoma-zverushka` (`docs/DEVD.md`) documents that the stock Android GKI kernel is built without `devtmpfs`.
   - Verified in our tablet's pulled [stock.config](file:///home/ross/projects/TB330FU-Linux/kernel/stock.config): `CONFIG_DEVTMPFS` is **not** set.
   - Therefore, `stage1` must mount `tmpfs` on `/dev` and create minimal static nodes, and a userspace netlink daemon (`tb330fu-devd` or equivalent) must manage `/dev` nodes, `/dev/block/by-name/*` symlinks, and sysfs `FIRMWARE` loading alongside `systemd-udevd`.
2. **`/dev/null` Ordering Hazard (`tb330fu-ubuntu/vendor-boot/stage1.sh`):**
   - On a fresh `tmpfs /dev`, any shell redirection `2>/dev/null` before `mknod /dev/null c 1 3` creates `/dev/null` as a **regular file**, causing `mknod` to fail with `EEXIST` and breaking `systemd` services that use `PrivateDevices=yes` (`226/NAMESPACE`).
   - Our `stage1.sh` must create `/dev/null` (`c 1 3`) **first** with no redirection.
3. **`vendor_boot` v4 Fragment Preservation:**
   - Only the platform `init_boot` ramdisk fragment in `vendor_boot` v4 should be replaced (with static `init` + BusyBox + `stage1.sh` + early `.ko` closure + `modules.load`), preserving DTB, bootconfig, and all other vendor ramdisk fragments.

## 3. Proposed Design (`PROPOSED`)
- **PID 1 Wrapper (`init`):** Minimal static AArch64 C binary (using `aarch64-linux-gnu-gcc -static`, raw syscalls/minimal libc) that logs to `/dev/kmsg` and `execve`s `/bin/busybox sh /etc/stage1.sh`.
- **Early `stage1.sh`:**
  1. Mount `proc`, `sysfs`, `tmpfs` on `/dev`, create `/dev/null` first (`c 1 3`), then `kmsg`, `console`, `tty`, `ptmx`, `zero`, `random`, `urandom`, and `devpts`.
  2. Load early MediaTek platform, regulator, MMC, watchdog, and display `.ko` modules in dependency order via BusyBox `insmod`.
  3. Wait for `10000000.topckgen`, `10001000.infracfg_ao`, `10005000.pinctrl`, `10012000.dvfsrc`, `mt6358-regulator`, and MMC controller `11230000.mmc` (internal eMMC) / `11240000.mmc` (SD fallback).
  4. Discover target root partition by ext4 label/UUID, `mknod` block device from sysfs `dev`, mount `/newroot`, move `/proc`, `/sys`, `/dev`, and `switch_root /newroot /sbin/init`.
- **Userspace `/dev` Lifecycle:** Reuse or adapt `tb330fu-devd` (`GPL-3.0-or-later`, `Type=notify`) to reconcile `/dev` after `switch_root` and feed `systemd-udevd`.

## 4. Risks & Reversibility
- **Reversibility:** High — `vendor_boot` is a standalone 64 MiB A/B partition; restoring stock `vendor_boot_<slot>` restores Android early boot.
- **Risks:** `BLOCKED` from physical testing until `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` stock `vendor_boot.img` and `boot.img` are acquired and backed up.
