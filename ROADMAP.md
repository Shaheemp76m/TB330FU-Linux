# TB330FU-Linux — Implementation Roadmap (Stages 1–13)

Status labels: `VERIFIED`, `IMPLEMENTED BUT NOT TESTED`, `PROPOSED`, `NOT IMPLEMENTED`, `BLOCKED`, `UNSUPPORTED`, `NOT TESTED ON PHYSICAL DEVICE`.

| Stage | Milestone | Status | Evidence / Notes |
|---|---|---|---|
| **Stage 1** | Repository & storage audit | `VERIFIED` | Audited `3e3767f`, `.gitignore`, `firmware` symlink (`11G`, immutable) |
| **Stage 2** | ARM64 Arch Linux ARM userspace | `IN PROGRESS` | ADR-0003 `PROPOSED`; Arch ARM `aarch64` rootfs builder next |
| **Stage 3** | `systemd` as PID 1 (QEMU) | `NOT IMPLEMENTED` | Target: `systemd` PID 1 + `journald` + `logind` + `udevd` in QEMU |
| **Stage 4** | Complete terminal environment | `IN PROGRESS` | BusyBox QEMU terminal `VERIFIED`; migrating main rootfs to Arch ARM `bash` + core CLI |
| **Stage 5** | Pacman package management | `NOT IMPLEMENTED` | `pacman -S`/`-Syu`/`-Q` in QEMU + `IgnorePkg` kernel protection |
| **Stage 6** | Networking & SSH (`usb0` / QEMU) | `IMPLEMENTED BUT NOT TESTED` | `tb330fu-usb-ncm` script written; OpenSSH + `systemd-networkd` pending |
| **Stage 7** | Signed update system (`tb330fu-update`) | `NOT IMPLEMENTED` | Manifest, SHA-256 + signatures, category separation, rollback |
| **Stage 8** | Stock firmware forensic analysis | `IN PROGRESS` | `110` files (`11.57 GB`) inventoried; `boot`/`vendor_boot`/`dtb` unpacked & `VERIFIED` |
| **Stage 9** | Hardware research & compat matrix | `IN PROGRESS` | `panfrost.ko` `6.6.118` compile `VERIFIED`; `Module.symvers`/BTF & modules analysis next |
| **Stage 10** | Hardware diagnostics (`tb330fu-hwtest`) | `NOT IMPLEMENTED` | Structured 17-subsystem diagnostic tool |
| **Stage 11** | QEMU reliability & failure suite | `VERIFIED` (BusyBox `stage1`) | `tests/qemu-boot-test.sh` 5/5 scenarios `VERIFIED`; Arch `systemd` QEMU tests pending |
| **Stage 12** | Dual-boot feasibility report | `IN PROGRESS` | `fstab.mt6768` confirms `11240000.mmc` SD; LK/`vendor_boot`/AVB/A-B report pending |
| **Stage 13** | Optional graphical readiness | `PROPOSED` | Deferred until terminal-first Arch ARM OS is validated |
| **Physical** | Tablet unlock / flash / hardware test | `BLOCKED` | Requires complete recovery verification & explicit user approval |
