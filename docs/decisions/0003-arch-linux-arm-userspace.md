# ADR-0003: Arch Linux ARM (`aarch64`) Distribution Identity & Package Architecture

**Status:** `PROPOSED` (replaces Ubuntu/Debian userspace direction in ADR-0001)
**Date:** `2026-12-13`

## 1. Problem
Select the permanent Linux userspace distribution, package manager, init system, and update protection model for `TB330FU-Linux` (terminal-first, 4 GB RAM, `aarch64`).

## 2. Decision (`PROPOSED`)
- **Distribution Identity:** `TB330FU-Linux`
- **Userspace Base:** **Arch Linux ARM (`aarch64`)** (minimal base rootfs, Pacman package management, `systemd` as PID 1, `bash` default shell).
- **Branding Boundary:** `/etc/os-release` identifies `NAME="TB330FU-Linux"`, `ID=tb330fu-linux`, `ID_LIKE=archarm arch`, without misclaiming official Arch Linux / Arch Linux ARM endorsement.
- **Kernel Protection:** Generic upstream `linux-aarch64` kernels from Arch Linux ARM repositories **must never** overwrite the TB330FU Android 15 GKI `6.6.118` kernel (`IgnorePkg = linux-aarch64*` + dedicated `tb330fu-kernel` package / `tb330fu-update` separated from Pacman app updates).
- **Previous Ubuntu Work:** `scripts/build-rootfs-base.sh` (`ubuntu-base-24.04.5`) is retained solely as a historical/reference artifact and will not be developed into the main OS.

## 3. Risks & Verification
- **Risks:** Arch Linux ARM official bootstrap tarball (`ArchLinuxARM-aarch64-latest.tar.gz`) uses upstream `alarm` mirrors and `pacman-key` initialization; QEMU `systemd` PID 1 + `pacman` operation must be verified in `qemu-system-aarch64` (TCG) before any hardware use.
- **Reversibility:** High — rootfs builds are self-contained and independent of `boot`/`vendor_boot`.
