# Development Host Inventory

**Status:** `VERIFIED` (inspected locally on 2026-12-10)

## System Summary

| Property | Value | Status |
|---|---|---|
| OS | Arch Linux (`ID=arch`, rolling) | `VERIFIED` |
| Kernel | `Linux archlinux 7.3.7-zen1-1-zen #1 ZEN SMP PREEMPT_DYNAMIC x86_64` | `VERIFIED` |
| CPU | `Intel(R) Celeron(R) CPU N3060 @ 1.60GHz` (2 cores, `x86_64`) | `VERIFIED` |
| RAM | `3.7 GiB` total (`2.2 GiB` available) | `VERIFIED` |
| Swap | `1.9 GiB` total (`1.4 GiB` free) | `VERIFIED` |
| Root/Home Disk (`/dev/sda6`) | `120 GiB` total, `72 GiB` used, `42 GiB` available (64% used) | `VERIFIED` |

## USB Topology (`lsusb`)

- `Bus 001 Device 001`: Linux Foundation 2.0 root hub (`1d6b:0002`)
- `Bus 002 Device 001`: Linux Foundation 3.0 root hub (`1d6b:0003`)
- `Bus 001 Device 004`: Genesys Logic, Inc. Hub (`05e3:0608`)
- Attached peripherals: HP 2.4G Mouse (`03f0:0064`), USB Keyboard (`1a2c:6b04`), HP Webcam (`04f2:b5db`), Realtek Bluetooth 4.2 Adapter (`0bda:b009`).
- Lenovo Tab M11 (`TB330FU`): Not currently connected (`NOT TESTED`).

## Installed Build & Device Tooling

| Tool | Path / Status | Notes |
|---|---|---|
| `git` | `/usr/bin/git` (`VERIFIED`) | Available |
| `adb` | `/usr/bin/adb` (`VERIFIED`) | Available; daemon starts on `tcp:5037` |
| `fastboot` | `/usr/bin/fastboot` (`VERIFIED`) | Available |
| `gcc` (host) | `/usr/bin/gcc` (`VERIFIED`) | Host x86_64 compiler |
| `aarch64-linux-gnu-gcc` | `MISSING` (`VERIFIED`) | Needed later for AArch64 glibc userspace/stage1 `init.c` |
| `clang` | `MISSING` (`VERIFIED`) | Note: Android kernel/module builds require Android Clang (`r510928`) rather than host clang |
| `dtc` | `/usr/bin/dtc` (`VERIFIED`) | Device Tree Compiler available |
| `qemu-aarch64` | `/usr/bin/qemu-aarch64` (`VERIFIED`) | User-mode AArch64 emulation available |
| `qemu-system-aarch64` | `/usr/bin/qemu-system-aarch64` (`VERIFIED`) | System-mode AArch64 emulation available |
| `mkbootimg` | `/usr/bin/mkbootimg` (`VERIFIED`) | Available |
| `python3` | `/usr/bin/python3` (`VERIFIED`) | Available |
| `make` / `cmake` / `ninja` / `meson` | `/usr/bin/*` (`VERIFIED`) | All installed |
| `debootstrap` | `MISSING` (`VERIFIED`) | Needed only if building Debian/Ubuntu rootfs from scratch |
| `buildroot` | `MISSING` (`VERIFIED`) | Optional if choosing Buildroot |
| `curl` / `wget` / `gh` | `/usr/bin/*` (`VERIFIED`) | Available |

## Host Resource Constraints

1. **RAM (`3.7 GiB`) & CPU (2 cores @ 1.60 GHz):** Full kernel compilation, QEMU rootfs builds, and LTO/BTF (`pahole`) passes will be memory- and CPU-constrained. Zram or adequate swap and `-j2` (or `-j1` during `pahole`/linking) should be used when we reach Phase 2/3.
2. **Disk (`42 GiB` free):** Sufficient for one kernel source + build tree (~15–20 GiB) and a rootfs (~6–10 GiB), but tight if multiple AOSP/NDK/kernel trees are kept simultaneously. Disk budgeting will matter in Phase 2.
