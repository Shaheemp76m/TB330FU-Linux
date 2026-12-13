# TB330FU-Linux Emergency Recovery Architecture (Stage 11C)

**Status:** `VERIFIED IN QEMU` (`tests/qemu-boot-test.sh`, `tests/test-recovery.sh`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Non-Destructive Recovery Guarantee

When any early-boot stage fails, `boot/stage1.sh` enters `recovery_mode()` instead of looping or panicking. It **never** formats, erases, `fsck -y`s, or writes to block devices automatically.

## 2. Failure Classification Codes

| Error Code | Trigger Condition |
|---|---|
| `ERR_EARLY_MOUNT` | `/proc`, `/sys`, `/dev`, or `/dev/pts` mount failure |
| `ERR_MODULE_LOAD` | Missing or failed `.ko` in `/lib/modules/modules.load` |
| `ERR_NO_STORAGE` | Zero block devices (`vd*`, `mmcblk*`, `sd*`) detected within timeout |
| `ERR_ROOT_NOT_FOUND` | Block devices exist, but requested `/dev/*`, `UUID=`, `PARTUUID=`, or `LABEL=` is absent |
| `ERR_UNSUPPORTED_FS` | `blkid` detects a non-`ext4` filesystem (e.g. `swap`, `vfat`, `f2fs`) |
| `ERR_CORRUPT_FS` | `ext4` mount fails with no valid `blkid` signature |
| `ERR_MOUNT_FAILED` | `ext4` mount fails despite valid `blkid` signature |
| `ERR_INVALID_ROOT_META` | Missing `/etc`, `/bin`, `/proc`, `/sys`, or `/dev` in mounted root |
| `ERR_MISSING_INIT` | `/sbin/init` missing or non-executable (including broken symlink target) |
| `ERR_MISSING_SHLIB` | Dynamically linked `/sbin/init` references `/lib/ld-linux-aarch64.so.1` which is missing |
| `ERR_SWITCH_ROOT_FAILED` | `--move` or `exec switch_root` failure |

## 3. Recovery Menu Actions

1. Open BusyBox emergency shell (`setsid cttyhack sh` with job control)
2. Display storage devices (`populate_block_nodes`, `/proc/partitions`, `blkid`)
3. Inspect filesystem metadata & mounts (`mount`, `df -h`)
4. View kernel logs (`dmesg | tail -n 30`)
5. Inspect `/proc/cmdline` & `/dev/.tb330fu-boot.log`
6. Rescan storage devices & retry boot
7. Reboot (`reboot -f`)
8. Power off (`poweroff -f`)
