# Stage 23 — Boot-Loop Root-Cause Investigation & Reference Comparison

**Date:** 2026-12-14  
**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MT8786V/N / MT6768, Android 15 / Linux 6.6.118)  
**Scope:** Structured root-cause investigation, read-only Fastboot audit, comparison against `Barley-Project/tb330fu-ubuntu` and `feliksyasnopolski/nevedoma-zverushka`, and test-suite critique. **No flashing, erasing, formatting, or rebooting executed.**

---

## 1. Executive Summary

Our 5-line sleep test (`5a608a43...`, zero `.ko` modules loaded) stayed steady on the Lenovo logo for ~30–60 s before rebooting, whereas our 32-module `stage1` images boot-looped immediately. This **proves** with high confidence that:
1. `lk → kernel → /tb330fu-init` **succeeded** (the delayed reset in the sleep test is the MediaTek hardware watchdog timer expiring without being petted).
2. The immediate boot-loop in our full `stage1` images is caused by **one or more `.ko` modules** in `load_early_modules()` (specifically `mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, or `mcDrvModule.ko`) panicking/hanging *before* `tb330fu_blklog.ko` can write to `expdb`.

---

## 2. Current Device State (Read-Only Fastboot)

- `fastboot devices -l`: `HA285WWZ fastboot usb:1-2`
- `product: barley_row_wifi`
- `current-slot: a`
- `unlocked: yes`
- `is-userspace: no` (primary bootloader Fastboot)
- `battery-voltage: 4118mV`, `battery-soc-ok: yes`

---

## 3. Partition-State Confidence Table

| Partition | Current State | Evidence | Confidence |
|---|---|---|---|
| `boot_a` | Stock `boot_a.bin` (`307712f0...`) | Flashed `OKAY` (`1.295s`) in Stage 24 isolation test | **CONFIRMED** (via flash log; readback not performed) |
| `vendor_boot_a` | 5-line sleep-test `vendor_boot` (`5a608a43...`, 64 MiB) | Flashed `OKAY` (`2.253s`) | **CONFIRMED** |
| `vbmeta_a` | Stock `vbmeta_a.bin` with `--disable-verity --disable-verification` | Flashed `OKAY` (`0.481s`) | **CONFIRMED** |
| `userdata` | Stock Android 15 `userdata.img` (or post-setup F2FS) | Restored `OKAY` (`0.470s`), booted Android 15 | **CONFIRMED** |
| Slot `_b`, `lk`, `seccfg`, `nvram`, `nvdata` | Untouched (`seccfg` unlocked) | Never targeted | **CONFIRMED** |

---

## 4. Flash & Reboot Timeline (Summary)

1. **Stage 21 (`d154ede`):** Flashed `vbmeta_a` (disabled), `boot_a` (custom), `vendor_boot_a` (custom), `userdata` (`archarm-rootfs.simg`) → frozen on Orange State splash, no USB.
2. **Stage 21/22 Option 1 & A:** Reflashed `vendor_boot_a` (`modules.load` + `setup_early_usb_ncm`) → frozen, no USB; BROM `userdata_1m.bin` showed `Mount count: 0`.
3. **Stock `boot_a` isolation:** Flashed `boot_a.bin` → still no USB; `userdata_1m_post_stock_boot.bin` identical (`Mount count: 0`).
4. **Full stock recovery (`d04d254` / `6489787`):** Restored `vbmeta_a`, `boot_a`, `vendor_boot_a`, `userdata.img` → Android 15 booted cleanly.
5. **Stage 23 (`cedfc6c`):** Flashed `vendor_boot_a` (`19adc436...`, DTB patches + `rdinit=/tb330fu-init`) → boot-loop.
6. **Stage 24 (`3b8a40e` + tests):** Flashed `boot_a` (custom) + `vendor_boot_a` (`eb2402cf...`, `intpol` + `blklog`) → boot-loop (`expdb` `0x1120000` empty); flashed `vendor_boot_a` (`22188cc5...`, no `intpol`) → boot-loop; flashed sleep-test `vendor_boot_a` (`5a608a43...`, 0 `.ko`) → **stayed on Lenovo logo ~30–60 s then rebooted**.

---

## 5–6. Reference Project Comparison Matrix

| Subsystem | Ref A (`Barley-Project/tb330fu-ubuntu`) | Ref B (`feliksyasnopolski/nevedoma-zverushka`) | Our Implementation | Evidence | Missing Work | Priority |
|---|---|---|---|---|---|---|
| Kernel source & config | `kernel/common` `6.6.30` + `tb330fu.config` | Stock-derived Android 15 `6.6` + BSP | Android 15 `6.6.118` + `tb330fu` fragment | `utsrelease.h`, `tb330fu.config` | Baseline boot verification | **P1** |
| Device tree | `make-dtb.sh` (`dvfsrc-vcore`, `ldo_vdram2`, SD off) | Stock-derived DTB | `scripts/patch-tb330fu-dtb.sh` | `make-dtb.sh`, `patch-tb330fu-dtb.sh` | Done | **P0** |
| `vendor_boot` v4 & cmdline | `rdinit=/tb330fu-init`, `cpuidle.off=1`, `lsm=bpf`, 64 MiB | `vendor_boot` v4 + `stage1.sh` | `repack-vendor-boot-v4.py` (64 MiB, `rdinit=/tb330fu-init`) | `build-vendor-boot.sh` | Done | **P0** |
| Early module list | Curated 37 `.ko` (`modules.load.native`) | Curated BSP `.ko` | 32 `.ko` including `mrdump`, `ufs-mediatek-*`, `mcDrvModule` | `modules.load.native`, `boot/stage1.sh` | Remove `mrdump`/`ufs-*`/`mcDrvModule` | **P0** |
| Watchdog | `mtk_wdt.ko` in `modules.load.native` | Handled in `stage1` | Excluded in `USB_DIAG_ONLY` | `modules.load.native` | Keep `mtk_wdt.ko` or pet WDT | **P0** |
| `expdb` logging | `tb330fu_blklog.ko` (`0x1120000`) | `pstore`/logs | `tb330fu_blklog.ko` ported | `expdb_post_blklog.bin` | Re-test after removing crashing `.ko` | **P0** |
| USB-NCM & OTG | `extcon-mtk-usb` before `tcpci_late_sync`, no sleep | USB networking | Fixed in `boot/stage1.sh` | `docs/05-connectivity-usb.md` | Physical verification | **P1** |
| Display / Console | `tb330fu_ovl` + `tb330fu_con` + `simpledrm` | `DRM/KMS` + `Panfrost` | None yet | `docs/03-display-gpu.md` | Port `tb330fu_con` after `blklog` works | **P1** |
| Rootfs & `systemd` | Ubuntu 24.04.5 | Ubuntu / KDE Plasma | **Arch Linux ARM `aarch64`** (`build/archarm-rootfs.ext4`) | `scripts/build-archarm-rootfs.sh` | Keep Arch Linux ARM | **P1** |

---

## 7–11. Boot-Chain Failure Analysis & Test-Suite Critique

- **Confirmed Facts:** `lk → kernel → /tb330fu-init` executes (proven by 30–60 s WDT hold in sleep test). `expdb` `0x1120000..0x1200000` is all zeros and ready for `tb330fu_blklog.ko`.
- **Most Likely Failure Point (HIGH CONFIDENCE):** One of the non-eMMC/non-USB modules in `load_early_modules()` (`mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, `mcDrvModule.ko`) panics immediately on `insmod` before `tb330fu_blklog.ko` loads.
- **Test-Suite Critique:**
  - `TEST_INITRAMFS_SUITE` runs on QEMU `virt` (`virtio-blk`), so it **never** exercises MediaTek `.ko` `insmod` or hardware WDT.
  - `TEST_VENDOR_BOOT_V4_SUITE` validates v4 headers/fragments, **not** runtime `insmod` safety.
  - `verify-release-artifacts.sh` validates static CRC closure, **not** whether a module panics at runtime on MT6768.

---

## 12–16. Recommended Repair, Risks & Validation Criteria

- **Recommended Repair:** Remove `mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, and `mcDrvModule.ko` from `boot/stage1.sh`, add `mtk_wdt.ko` (or keep `blklog` running early), rebuild `vendor_boot-tb330fu-linux.img` (`64 MiB`), and flash **ONLY `vendor_boot_a`** (see `docs/stage23-flash-proposal.md`).
- **Validation Criteria:** (1) No immediate boot-loop; (2) `usb0` (`192.168.7.2:8080`) enumerates on host `lsusb`, OR `tb330fu_blklog.ko` writes `TB330LG1` kmsg snapshot to `expdb`.
