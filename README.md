# TB330FU-Linux

An independent, reproducible Linux operating system and cyberdeck platform for the **Lenovo Tab M11 (`TB330FU`, Wi-Fi)**.

> [!IMPORTANT]
> **Project Status:**
> - **Stage 1 (Repo & Immutable Firmware Audit):** `VERIFIED` (`firmware` symlink `11G` verified immutable on `/dev/sda8`)
> - **Stage 2–5 (Arch Linux ARM Rootfs, `systemd`, Pacman):** `IN PROGRESS` (ADR-0003 `PROPOSED`; BusyBox QEMU terminal `VERIFIED`; Arch ARM `aarch64` bootstrap next)
> - **Stage 8 (Stock Firmware Forensics):** `IN PROGRESS` (`110` files inventoried, `boot`/`vendor_boot` v4 & `MT6768` DTB unpacked & `VERIFIED` as `S2003138_261010_ROW`)
> - **Phase 3/4 (`stage1` & Kernel Prep):** `VERIFIED` in QEMU (`boot/init`, `stage1.sh` recovery mode, `qemu-boot-test.sh` 5/5 scenarios; `panfrost.ko` `6.6.118` compile `VERIFIED`)
> - **Physical Tablet Boot / Flashing:** `BLOCKED` / `NOT TESTED ON PHYSICAL DEVICE` (bootloader locked; requires verified recovery & explicit approval)

## Project Purpose

This project aims to build a native, lightweight ARM64 Linux distribution for the Lenovo Tab M11 (`TB330FU`)—booting directly via `vendor_boot` into `systemd`, Wayland, and a custom tablet/cyberdeck interface—while preserving full reproducibility and a verified recovery path back to stock Android.

## Target Hardware (`VERIFIED` via ADB)

| Property | Value |
|---|---|
| **Device** | Lenovo Tab M11 (`TB330FU`, `barley_row_wifi`) |
| **SoC / Platform** | MediaTek `mt6768` (`ro.hardware`: `mt8786`), ARM64 (`aarch64`) |
| **RAM** | 4 GB (`3905668 kB` usable `MemTotal`) |
| **Storage** | 64 GB eMMC (`userdata` on `mmcblk0p52`) |
| **Stock Firmware Observed** | `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15) |
| **Stock Kernel Observed** | `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` (`CONFIG_CFI_CLANG=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_DEBUG_INFO_BTF_MODULES=y`) |

## Architecture Direction

- **Boot:** Custom Android `vendor_boot` v4 `stage1` (replacing only the `init_boot` ramdisk fragment) -> `switch_root` to native Linux root on `userdata` (`mmcblk0p52`) or SD fallback (`mmcblk1p1`).
- **Kernel:** Android 15 GKI 6.6-based kernel matching target `vermagic`, symbol CRCs, and split-BTF requirements, retaining MediaTek BSP modules where required.
- **Graphics & Input:** Native Linux DRM/KMS + Mesa/Panfrost (`Mali-G52 MC2`) + Wayland compositor.
- **Userspace:** Lightweight ARM64 Linux rootfs with `systemd`, PipeWire, BlueZ, and a tablet-first dark workstation UI.

## Documentation

| Document | Contents |
|---|---|
| [Hardware Inventory](docs/hardware-inventory.md) | Verified hardware profile from target unit |
| [Firmware Inventory](docs/firmware-inventory.md) | Stock Android 15 firmware, kernel, and lock state |
| [Partition Map](docs/partition-map.md) | Full `/dev/block/by-name/` A/B partition layout |
| [Development Host](docs/development-host.md) | Arch Linux build host baseline and constraints |
| [Build Environment](docs/build-environment.md) | Phase 2 toolchain, packages, and workspace layout |
| [Research Comparison](docs/research-comparison.md) | Analysis of `nevedoma-zverushka` and `tb330fu-ubuntu` |
| [Boot Chain Research](docs/boot-chain-research.md) | MediaTek `BROM -> Preloader -> LK -> vendor_boot -> stage1` |
| [Hardware Compatibility](docs/hardware-compatibility.md) | Subsystem status matrix (`NOT TESTED` on target unit) |
| [Recovery Plan](docs/recovery-plan.md) | Pre-flash backup checklist and recovery tiers |

## Host Verification

Run the non-destructive host environment check:

```bash
./scripts/check-host.sh
```

## Safety & Recovery

- Do **not** unlock the bootloader or flash `vendor_boot` / `boot` / `userdata` until stock firmware images matching `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` are backed up and verified.
- Never flash firmware from other variants (e.g., `TB330XU`) or mix `boot` and `vendor_boot` builds with mismatched GKI `vermagic`/CRC/BTF metadata.
- Proprietary firmware, vendor `.ko` modules, and device images are excluded from this repository via [`.gitignore`](.gitignore).

## Upstream Research & Credits

- [feliksyasnopolski/nevedoma-zverushka](https://github.com/feliksyasnopolski/nevedoma-zverushka) (`GPL-3.0-or-later`)
- [Barley-Project/tb330fu-ubuntu](https://github.com/Barley-Project/tb330fu-ubuntu) (`GPL-3.0-or-later`)
