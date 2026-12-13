# TB330FU-Linux Boot Failure Injection & Automated Testing (Stage 11H)

**Status:** `VERIFIED IN QEMU` / `VERIFIED ON HOST` (`NOT TESTED ON PHYSICAL DEVICE`)

---

## 1. Automated Test Matrix

| Scenario | Test Script | Observed Result |
|---|---|---|
| Normal BusyBox root boot, non-root login, TTY job control | `tests/qemu-boot-test.sh` | `VERIFIED IN QEMU` |
| Missing root device (`/dev/vdz`) | `tests/qemu-boot-test.sh` | `VERIFIED IN QEMU` (`ERR_NO_STORAGE`) |
| Missing `/sbin/init` | `tests/qemu-boot-test.sh` | `VERIFIED IN QEMU` (`ERR_MISSING_INIT`) |
| Corrupted `ext4` image | `tests/qemu-boot-test.sh` | `VERIFIED IN QEMU` (`ERR_CORRUPT_FS`) |
| Interactive emergency shell & diagnostics | `tests/qemu-boot-test.sh` | `VERIFIED IN QEMU` (`EMERG_SHELL_OK`) |
| `root=UUID=...`, `root=LABEL=...`, `/run/tb330fu-boot.log` handoff | `tests/test-initramfs.sh` | `VERIFIED IN QEMU` |
| Wrong root UUID (`UUID=0000...`) | `tests/test-initramfs.sh` | `VERIFIED IN QEMU` (`ERR_ROOT_NOT_FOUND`) |
| Unsupported filesystem (`swap`) | `tests/test-recovery.sh` | `VERIFIED IN QEMU` (`ERR_UNSUPPORTED_FS`) |
| Invalid root metadata (missing `/etc`) | `tests/test-recovery.sh` | `VERIFIED IN QEMU` (`ERR_INVALID_ROOT_META`) |
| Missing shared library / dynamic linker (`ld-linux-aarch64.so.1`) | `tests/test-recovery.sh` | `VERIFIED IN QEMU` (`ERR_MISSING_SHLIB`) |
| Interactive recovery poweroff (option 8) | `tests/test-recovery.sh` | `VERIFIED IN QEMU` |
| Arch Linux ARM `systemd` PID 1, `pacman`, `sshd`, `eth0` | `tests/qemu-archarm-test.sh` | `VERIFIED IN QEMU` |
| Network unavailable (`-nic none`) + local login + handoff log | `tests/test-firstboot.sh` | `VERIFIED IN QEMU` |
| Signed update verify, tampered payload/sig, incomplete bundle, category guard, rollback | `tests/test-update-recovery.sh` | `VERIFIED ON HOST` |
| Boot v4 packaging (`boot.img` <= 32 MiB, SHA-256 unpack parity) | `tests/validate-tb330fu-boot.sh` | `VERIFIED ON HOST` |

## 2. Tests Requiring Physical Hardware

- MediaTek `11230000.mmc` eMMC & `11240000.mmc` SD probe (`mtk-mmc.ko`)
- `lk.img` Boot v4 + `vendor_boot` v4 handoff, `mediatek-drm.ko`, Mali-G52, touchscreen, Wi-Fi/BT, audio, PMIC, USB-C OTG gadget.
