# TB330FU-Linux Physical Installation Readiness Gate (Stage 11)

**Status:** `BLOCKED` (Physical device untouched; recovery & bootloader prerequisites pending)

---

## 1. What Is Verified (Host & QEMU Only)

- `VERIFIED ON HOST`: CRC-preserving `6.6.118` kernel `Image` (`0` CRC mismatches vs `boot.img`, `0` broken imports across `344` vendor `.ko`s), `boot.img` v4 packaging/unpack parity, `tb330fu-update` Ed25519 + rollback, `tb330fu-hwtest` 17-subsystem diagnostics.
- `VERIFIED IN QEMU`: BusyBox `stage1` initramfs (`UUID=`/`LABEL=`/`/dev/*`, 8 failure codes, interactive Emergency Recovery, `/run/tb330fu-boot.log` handoff), Arch Linux ARM `aarch64` + `systemd` PID 1 + `pacman` + `sshd` + `-nic none` resilience.

## 2. Blocking Gates Before Any Physical Tablet Experiment

1. **Exact Stock Recovery Verification (`BLOCKED`):** Complete, authenticated stock `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` restoration procedure verified end-to-end.
2. **Bootloader Unlock State:** Device currently has locked bootloader / Verified Boot (`AVB`).
3. **`vendor_boot` v4 Repacking (`NOT IMPLEMENTED`):** Offline repacking & validation of `vendor_boot.img` (swapping only `vendor_ramdisk02` with `stage1.cpio.lz4` + `modules.load`) on a verified working copy.
4. **Explicit User Approval (`AI_RULES.md` §3.2):** Required for every exact partition command before touching the physical tablet.
