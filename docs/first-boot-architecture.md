# TB330FU-Linux First-Boot Architecture (Stage 11A / 11K)

**Status:** `VERIFIED IN QEMU` (stage1 → `systemd` PID 1 → `tb330fu` login) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. End-to-End Boot Sequence

```
Android Bootloader (MediaTek lk, boot.img v4 + vendor_boot.img v4)
  └─> [01_KERNEL_STARTED] Linux 6.6.118 ARM64 (CRC-preserving)
        └─> [02_INITRAMFS_STARTED] /init -> /etc/stage1.sh (BusyBox)
              └─> [03_EARLY_INIT] /proc, /sys, /dev (devtmpfs/tmpfs), devpts
                    └─> [04_HARDWARE_DISCOVERY] Early .ko modules (if present)
                          └─> [05_STORAGE_DISCOVERY] /dev/*, UUID=, PARTUUID=, LABEL=, or 11230000.mmc/11240000.mmc
                                └─> [06_ROOT_DETECTED] Block node + blkid check
                                      └─> [07_ROOT_MOUNTED] ext4 rw,noatime -> /newroot
                                            └─> [08_ROOT_VALIDATED] /etc,/bin,/proc,/sys,/dev + /sbin/init + ld-linux-aarch64.so.1
                                                  └─> [09_SWITCH_ROOT] Copy /dev/.tb330fu-boot.log -> /newroot/run/tb330fu-boot.log, exec switch_root
                                                        └─> [10_SYSTEMD_STARTED] systemd PID 1 + journald + udevd + logind
                                                              └─> [11_SYSTEM_READY] tb330fu-firstboot + serial-getty + sshd
```

---

## 2. Stage Definitions

| Marker | Input | Output / Evidence | Failure Code & Recovery |
|---|---|---|---|
| `01_KERNEL_STARTED` | Bootloader handoff | Kernel `dmesg` | Pre-kernel failures are outside initramfs visibility |
| `02_INITRAMFS_STARTED` | `/init` exec | `BOOT_ID`, `KERNEL`, `INITRAMFS` | Kernel panic if initramfs missing |
| `03_EARLY_INIT` | `/proc`, `/sys`, `/dev` | `devtmpfs` (or `tmpfs` fallback), static nodes | `ERR_EARLY_MOUNT` -> Emergency Recovery |
| `04_HARDWARE_DISCOVERY` | `/lib/modules/modules.load` | Loaded early `.ko` modules | `ERR_MODULE_LOAD` -> Emergency Recovery |
| `05_STORAGE_DISCOVERY` | `root=` or eMMC/SD fallback | Resolved block node in `/dev` | `ERR_NO_STORAGE` / `ERR_ROOT_NOT_FOUND` (10s timeout) |
| `06_ROOT_DETECTED` | Resolved block node | `blkid` filesystem probe | `ERR_UNSUPPORTED_FS` if non-ext4 |
| `07_ROOT_MOUNTED` | `mount -t ext4` | `/newroot` mounted | `ERR_CORRUPT_FS` or `ERR_MOUNT_FAILED` |
| `08_ROOT_VALIDATED` | `/newroot` dirs, `/sbin/init`, `ld-linux-aarch64.so.1` | Validated userspace entrypoint | `ERR_INVALID_ROOT_META` / `ERR_MISSING_INIT` / `ERR_MISSING_SHLIB` |
| `09_SWITCH_ROOT` | `--move /dev /sys /proc` | `/newroot/run/tb330fu-boot.log` written, `exec switch_root` | `ERR_SWITCH_ROOT_FAILED` |

---

## 3. Boot Log Handoff (Stage 11K)

`boot/stage1.sh` records `BOOT_ID`, `KERNEL`, `INITRAMFS`, `ROOT_SPEC`, `ROOT_DEV`, stage transitions, and `RECOVERY_STATUS=NONE` into `/dev/.tb330fu-boot.log` and copies it to `/newroot/run/tb330fu-boot.log` before `switch_root`. Persistent journal logs live in `/var/log/journal` once `systemd-journald` mounts root.
