# TB330FU-Linux

An independent, reproducible, terminal-first **ARM64 Linux** operating system and future cyberdeck platform for the **Lenovo Tab M11 (`TB330FU`, Wi-Fi)**, built on **Arch Linux ARM (`aarch64`)** and **`systemd`**.

> [!IMPORTANT]
> **Project Status (Evidence-Based):**
> - **Stage 1 (Repo & Immutable Firmware Audit):** `VERIFIED` (`firmware` symlink `11G` verified read-only)
> - **Stage 2–6 (Arch Linux ARM Rootfs, `systemd` PID 1, Terminal, `pacman`, `sshd`):** `VERIFIED IN QEMU` (`systemd 262.2-1` PID 1, `tb330fu-devd`, `networkd`, `sshd`, `serial-getty@ttyAMA0`)
> - **Stage 7 (`tb330fu-update` Signed Updater & Rollback):** `VERIFIED ON HOST` (Ed25519 + SHA-256 + category guard + rollback)
> - **Stage 8–9 (Stock Firmware Forensics & CRC-Preserving `6.6.118` Kernel):** `VERIFIED ON HOST` (`422` `.ko`s analyzed; `build/tb330fu-kernel/arch/arm64/boot/Image` compiled with `0` CRC mismatches vs `boot.img` & `0` broken imports across `344` vendor `.ko`s)
> - **Stage 10 (`tb330fu-hwtest` 17-Subsystem Diagnostics):** `VERIFIED ON HOST` (`--json` + evidence-based statuses; `NOT TESTED ON PHYSICAL DEVICE`)
> - **Stage 11 (First-Boot, `UUID=`/`LABEL=` Initramfs, Recovery, Boot v4 Packager):** `VERIFIED IN QEMU` / `VERIFIED ON HOST` (`qemu-boot-test.sh`, `test-initramfs.sh`, `test-recovery.sh`, `test-update-recovery.sh`, `validate-tb330fu-boot.sh`)
> - **Stage 12 (Stock Recovery Engineering & Offline `vendor_boot` v4 Packaging):** `VERIFIED ON HOST` (`repack-vendor-boot-v4.py`, `validate-vendor-boot-v4.sh`, `test-vendor-boot-v4.sh`)
> - **Stage 13–14 (Stock Recovery Audit & Tool/Auth Analysis):** `VERIFIED ON HOST` (Corrected Readiness: **Level 1**, formal decision: **`NO-GO`** / `NOT TESTED ON PHYSICAL DEVICE`)
> - **Stage 15A–B (Live ADB Recon & Driver/Diagnostic Integration):** `VERIFIED FROM LIVE ANDROID ADB` & `VERIFIED ON HOST` (`11/11` priority drivers `0` bad CRCs via `audit-driver-integration.py`; `25`-subsystem `tb330fu-hwtest`; `10-usb-ncm.network` + `modules-load.d/tb330fu.conf`; `NOT TESTED ON PHYSICAL LINUX`)
> - **Stage 16–23 (Physical Boot, `systemd` PID 1, USB-NCM & SSH):** `VERIFIED ON PHYSICAL DEVICE` (`v0.1-first-working-prototype`, `v0.2-arch-systemd-otg`, `v0.3-arch-ssh-usb-ncm`: `usb0` `192.168.7.2/24`, `sshd` active)
> - **Stage 25–26 (Native DRM Display, TTY & Remote Keyboard):** `VERIFIED ON PHYSICAL DEVICE` (`v0.4-display-tty-kbd`: `tb330fu_fb.ko` + `simpledrm.ko` + `tb330fu-tty` + `tb330fu-kbd` persistent; `pacman` working via USB-NCM NAT)
> - **Stage 27 (Native Wi-Fi `wlan_drv_gen4m_6768`):** `BLOCKED` (all 12 modules load cleanly; blocked at `/dev/wmtWifi` `WMT-CORE: no hif info!` / `g_pdev is NULL` — see [docs/issue-wifi-bringup.md](docs/issue-wifi-bringup.md))

---

## Project Vision

`TB330FU-Linux` is **not** Termux, a chroot, or an Android launcher. The final installation philosophy is **Full Android Replacement** on internal eMMC (`mmcblk0p52`): a native, maintainable ARM64 Linux distribution booting directly into `systemd`, Pacman, and eventually a lightweight Wayland tablet/cyberdeck environment—while preserving full reproducibility and a verified restoration path back to stock Android 15 before any device experiment.

---

## Architecture Overview

| Layer | Design |
|---|---|
| **Boot & Recovery (`boot/`)** | Custom diagnostic `stage1` initramfs (`boot/init` + `boot/stage1.sh` + static BusyBox) with boot-stage tracking, rootfs validation, and interactive **RECOVERY MODE** shell on mount/init failures. |
| **Kernel (`upstream/kernel-common`)** | Android 15 GKI `6.6.118` (`clang-r510928`) built via `scripts/build-tb330fu-kernel.sh` (`kernel/stock.config` + `kernel/tb330fu-arch.fragment`), preserving `CONFIG_MODVERSIONS`/`kCFI`/`MODULE_SIG_PROTECT` (`0` broken imports across `344` vendor `.ko`s). QEMU tests use a separate minimal `virt` kernel (`build/qemu-kernel/`). |
| **Userspace (`scripts/build-archarm-rootfs.sh`)** | Minimal **Arch Linux ARM (`aarch64`)** rootfs (`149` packages, `systemd` PID 1, `bash`, `openssh`, `sudo`, `pacman` with `IgnorePkg = linux-aarch64*` kernel protection). |
| **Device & System Services (`src/devd/`, `systemd/`)** | `tb330fu-devd` (static ARM64 uevent/node manager), `tb330fu-zram` (2 GiB lz4 swap), `tb330fu-usb-ncm` (`usb0` gadget SSH), `systemd-networkd`, `systemd-resolved`, `sshd`. |
| **Graphics (Future Stage 13)** | Deferred until terminal-first OS and hardware support are validated; targets DRM/KMS + Mesa/Panfrost (`Mali-G52 MC2`) + Wayland. |

---

## Target Hardware (`VERIFIED` via ADB & Stock Firmware)

| Property | Value |
|---|---|
| **Device** | Lenovo Tab M11 (`TB330FU`, `barley_row_wifi`) |
| **SoC / Platform** | MediaTek `mt6768` (`ro.hardware`: `mt8786`), ARM64 (`aarch64`) |
| **GPU** | Mali-G52 MC2 |
| **RAM** | 4 GB (`3905668 kB` usable `MemTotal`) |
| **Storage** | 64 GB eMMC (`userdata` on `mmcblk0p52`) + microSD (`11240000.mmc`) |
| **Stock Firmware Observed** | `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15) |
| **Stock Kernel Observed** | `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` (`CONFIG_CFI_CLANG=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_DEBUG_INFO_BTF_MODULES=y`) |

---

## Repository Layout

| Path | Purpose |
|---|---|
| `boot/` | Diagnostic `stage1` initramfs (`init.c`, `stage1.sh`, `Makefile`) |
| `scripts/` | Host-only build & verification scripts (`check-host.sh`, `build-qemu-kernel.sh`, `pack-stage1-ramdisk.sh`, `build-archarm-rootfs.sh`, `firmware-inventory.py`) |
| `src/devd/` | Static ARM64 device node manager (`tb330fu-devd`) |
| `systemd/` | `tb330fu-devd`, `tb330fu-zram`, and `tb330fu-usb-ncm` systemd unit files |
| `tests/` | Host-only QEMU boot & failure-injection suites (`qemu-boot-test.sh`, `qemu-archarm-test.sh`) |
| `docs/` | Engineering journal, ADRs (`docs/decisions/`), hardware/firmware/partition inventories, recovery plan |
| `firmware-analysis/` | Read-only stock firmware inventory & unpacked boot/DTB analysis reports |

---

## Host-Only Quick Start (QEMU)

All current builds and tests run safely on the Arch Linux host with **zero tablet modification**:

```bash
# 1. Verify host build dependencies
./scripts/check-host.sh

# 2. Build minimal 6.6.118 ARM64 QEMU 'virt' test kernel
./scripts/build-qemu-kernel.sh

# 3. Pack diagnostic stage1 initramfs
./scripts/pack-stage1-ramdisk.sh

# 4. Bootstrap Arch Linux ARM (aarch64) + systemd rootfs (fakeroot, no sudo)
./scripts/build-archarm-rootfs.sh

# 5. Run QEMU verification suites
./tests/qemu-boot-test.sh       # stage1 + 5 failure-injection scenarios
./tests/qemu-archarm-test.sh    # Arch Linux ARM + systemd PID 1 boot & login
```

---

## Documentation

| Document | Contents |
|---|---|
| [Engineering Journal](docs/journal.md) | Chronological development log, errors, and verification evidence |
| [Implementation Roadmap](ROADMAP.md) | Stages 1–13 status and evidence tracking |
| [ADR-0003: Arch Linux ARM](docs/decisions/0003-arch-linux-arm-userspace.md) | Distribution architecture decision |
| [Hardware Inventory](docs/hardware-inventory.md) | Verified hardware profile from target unit |
| [Firmware Inventory](docs/firmware-inventory.md) | Stock Android 15 firmware, kernel, and lock state |
| [Partition Map](docs/partition-map.md) | Full `/dev/block/by-name/` A/B partition layout |
| [Boot Chain Research](docs/boot-chain-research.md) | MediaTek `BROM -> Preloader -> LK -> vendor_boot -> stage1` |
| [Hardware Compatibility](docs/hardware-compatibility.md) | Subsystem status matrix (`NOT TESTED` on target unit) |
| [Recovery Plan](docs/recovery-plan.md) | Pre-flash backup checklist and recovery tiers |

---

## Safety & Recovery

- Do **not** unlock the bootloader or flash `vendor_boot` / `boot` / `userdata` until stock firmware images matching `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` are backed up and verified.
- Never flash firmware from other variants (e.g., `TB330XU`) or mix `boot` and `vendor_boot` builds with mismatched GKI `vermagic`/CRC/BTF metadata.
- Proprietary firmware, vendor `.ko` modules, and device images are excluded from this repository via [`.gitignore`](.gitignore).

## Upstream Research & Credits

- [feliksyasnopolski/nevedoma-zverushka](https://github.com/feliksyasnopolski/nevedoma-zverushka) (`GPL-3.0-or-later`)
- [Barley-Project/tb330fu-ubuntu](https://github.com/Barley-Project/tb330fu-ubuntu) (`GPL-3.0-or-later`)
