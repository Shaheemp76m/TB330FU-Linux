# TB330FU-Linux — Dependency-Aware Engineering Roadmap

Status labels: `VERIFIED`, `IN PROGRESS`, `PROPOSED`, `NOT TESTED`, `BLOCKED`, `UNSUPPORTED`.

## Completed & Active Host-Only Foundation

| Phase | Milestone | Status | Notes |
|---|---|---|---|
| **Phase 0** | Device & host reconnaissance | `VERIFIED` | `TB330FU` (`mt6768`/`mt8786`, Android 15 `17.0.502_ST_261010`, `6.6.118-android15-8`), Arch host checked |
| **Phase 1** | Upstream TB330FU research | `VERIFIED` | Inspected `nevedoma-zverushka` & `tb330fu-ubuntu` ([research-comparison.md](docs/research-comparison.md)) |
| **Phase 2** | Host toolchain & `kernel/common` prep | `VERIFIED` | `clang-r510928`, `aarch64-linux-gnu-gcc`, `bc`, `pahole`, `bpftool`, `modules_prepare` for `6.6.118` |
| **Phase 3** | Kernel & out-of-tree module builds | `IN PROGRESS` | `modules_prepare` & `panfrost.ko` compile `VERIFIED` (`6.6.118`); `Module.symvers`/BTF & full `Image` `BLOCKED`/`NOT TESTED` |
| **Phase 4a** | `stage1` `init` + `stage1.sh` + CPIO tooling | `VERIFIED` (host) | `boot/init` + `busybox` (`qemu-aarch64` `VERIFIED`), `stage1.sh` + `pack-stage1-ramdisk.sh` `VERIFIED`; hardware boot `BLOCKED` |
| **Phase 4b** | Userspace `/dev` daemon (`tb330fu-devd`) | `VERIFIED` (host) | Cross-compiled AArch64 static binary & `qemu-aarch64` `VERIFIED`; live uevent/coldboot `NOT TESTED` |
| **Phase 5** | Reproducible ARM64 rootfs builder | `IN PROGRESS` | Ubuntu `24.04.5` base + `tb330fu-devd`/`zram`/`usb-ncm` overlay `VERIFIED` in `qemu-aarch64`; `apt`/ext4 image `NOT TESTED` |
| **Phase 7** | Lightweight Wayland desktop prototype | `PROPOSED` | Minimal `wlroots` compositor + OSK (`wvkbd`), testable in `qemu-system-aarch64` |

## Hardware & Recovery-Gated Phases (`BLOCKED`)

| Phase | Milestone | Status | Blocker / Gate |
|---|---|---|---|
| **Recovery** | Stock `17.0.502_ST_261010` firmware backup | `BLOCKED` | Official Lenovo Software Fix login failing; `archive.org`/`lolinet` lack `17.0.502` |
| **Phase 4c** | Bootloader unlock & `vendor_boot` flash | `BLOCKED` | Requires verified stock `17.0.502` recovery images + explicit user approval |
| **Phase 6** | Physical hardware integration | `NOT TESTED` | Display, touch, Panfrost, Wi-Fi/BT, audio, suspend/resume on real `TB330FU` |
| **Phase 8–9** | Distro packaging & cyberdeck hardware | `PROPOSED` | Depends on Phase 6/7 hardware validation |

## Dependency Order (Host-Only Track)
1. **Static AArch64 BusyBox + `stage1` CPIO packager & offline validator** (`boot/`)
2. **`tb330fu-devd` userspace `/dev` daemon** (`src/devd/`, cross-compiled & QEMU-tested)
3. **Out-of-tree `panfrost.ko` / `gpu_sched.ko` build validation** (`kernel/`, against `build/kernel-6.6.118/`)
4. **Minimal ARM64 rootfs builder + QEMU boot validation** (`rootfs/`, `tests/`)
5. **Wayland compositor & tablet UI prototype** (`desktop/`)
