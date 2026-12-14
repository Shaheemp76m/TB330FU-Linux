# Stage 22 — Reference Architecture Analysis & TB330FU-Linux Comparison

**Date:** 2026-12-14  
**Target Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MediaTek MT8786V/N / MT6768, ARM64, Android 15 / Linux 6.6.118 GKI)  
**Scope:** Research, source inspection, architectural comparison, and root-cause analysis of our Stage 21/22 boot failures. **No physical flashing, no tablet modifications, no firmware edits, and no Ubuntu userspace adoption.**

---

## 1. Executive Summary

`Barley-Project/tb330fu-ubuntu` achieves a working, GPU-accelerated native Linux desktop (Ubuntu 24.04.5 + GNOME/Plasma + Waydroid) on the exact Lenovo Tab M11 `TB330FU` by **treating the stock Android 15 GKI kernel (or a strict ABI-preserving rebuild of it) as an immutable platform foundation**, while replacing only `vendor_boot` (`fragment[2]` + DTB + `vendor_cmdline`) and `userdata` (`ext4` rootfs).

Comparing `Barley-Project/tb330fu-ubuntu` against `TB330FU-Linux` reveals **five concrete architectural causes** explaining why our Stage 21/22 boot attempts stalled at the Lenovo/Orange-State splash screen with zero USB enumeration and zero `userdata` mount count:
1. **No `rdinit=/tb330fu-init` in `vendor_cmdline`:** Our `vendor_boot` kept `bootopt=64S3,32N2,64N2` without `rdinit=/tb330fu-init`.
2. **DTB `fw_devlink` & regulator traps:** Our DTB kept `dvfsrc-vcore-supply`/`req-vcore` on `mmc@11230000` (blocking `mtk-mmc` probe when `dvfsrc` is absent) and lacked `regulator-always-on` on `ldo_vdram2` (DRAM VDDQ shut off at 30 s).
3. **USB-C OTG/NCM module order & dependencies:** `extcon-mtk-usb.ko` must load **before** `tcpci_late_sync.ko` with **no sleep** (`i2c-mt65xx`, `mt635x-auxadc`, `sc8989x_charger`, `rt_pd_manager`), plus `usb_role` (`none` → `device`) fallback.
4. **No `INT_POL` (`0x0c53a650`) fix:** Without `tb330fu_intpol.ko`, loading `i2c-mt65xx` on ROW 6.6 DTB (`LEVEL_HIGH`) causes an interrupt storm on CPU0.
5. **No framebuffer console (`fbcon`/`VT`) or persistent `expdb` kmsg logger:** GKI has no `fbcon`, and `lk` keeps the splash frozen until `tb330fu_con.ko` / `simpledrm.ko` draws to `0x7c8e0000` (with MediaTek OVL `0x600` flip + end-of-buffer address).

**Recommended Strategy:** **Strategy B (Stock-derived GKI kernel with CRC-verified minimal Kconfig fragment + Arch Linux ARM userspace)**, starting with **Strategy A (stock `boot-debug.img` / `boot.img`)** as Milestone 1 to prove `stage1` → `usb0` → `systemd` on real hardware first.

---

## 2. Reference Repository Identity & Metadata

- **Repository URL:** `https://github.com/Barley-Project/tb330fu-ubuntu`
- **Local Research Path:** `research/reference-tb330fu-ubuntu/` (gitignored, isolated from production tree)
- **Branch:** `main`
- **Exact Commit:** `684d207fbe7fc3b8a3d7c704c949055f8787daf9` (*"Docs: Waydroid works with the own kernel; refresh status and known issues"*)
- **Release Tags:** None in shallow clone
- **License:** GNU General Public License v3.0 (`LICENSE`, `LICENSES/`)
- **Structure:** `docs/` (13 docs), `vendor-boot/` (`build-vendor-boot.sh`, `make-dtb.sh`, `stage1.sh`, `modules.load.*`, `modules.vendor`), `kernel-config/` (`tb330fu.config`, `tb330fu-sukisu.config`), `kernel-modules/` (13 out-of-tree C/Python modules: `gkiunlock`, `intpol`, `blklog`, `harvest`, `ovl`, `con`, `fb`, `shot`, `peek`, `ppmtemp`, `spmstub`, `simpledrm`, `panfrost`), `scripts/` (`kernel/`, `verify/`, `research/`, `lib/`), `rootfs/`, `patches/`, `tools/`.
- **Build Requirements:** `bash`, `python3` (`pyelftools`), `make`, `git`, `curl`, `clang` (Android r510928), `pahole`, `lz4`, `cpio`, `qemu-user`, `fdtput`, `dtc`, `e2fsprogs`, `aarch64-linux-gnu-gcc`.

---

## 3. Reference Architecture Explanation

```
Preloader -> LK -> vendor_boot (dtb + vendor_cmdline + 3 ramdisk fragments) + boot (6.6.30 GKI)
  ├── frag[0]: stock vendor_ramdisk00 (byte-for-byte preserved)
  ├── frag[1]: stock recovery (byte-for-byte preserved)
  └── frag[2]: custom stage1 (/tb330fu-init, static BusyBox, stage1.sh, 42 vendor .ko + 7 custom .ko)
        ├── load modules.load.native (37 vendor .ko)
        ├── insmod tb330fu_intpol.ko (programs 0x0c53a650 INT_POL)
        ├── insmod modules.load.display (ovl, con, fb, simpledrm)
        ├── insmod tb330fu_blklog.ko (writes kmsg snapshots to expdb @ 0x1120000)
        ├── insmod modules.load.extra + stage OTG modules to /dev/.tb330fu/mods
        ├── discover rootfs on eMMC p52 (LABEL + UUID + min-sectors)
        └── switch_root -> /sbin/init (systemd PID 1, Ubuntu 24.04.5)
```

---

## 4. Kernel Strategy Analysis

- **Stock GKI + Optional ABI-Safe Rebuild:** Uses `kernel/common` at `94c1a24cabd5` (or ROW074 `boot-debug.img` `6.6.30-android15-8-gda510ce0fdcf-4k`).
- **Config Fragment (`kernel-config/tb330fu.config`):** Enables `PID_NS`, `USER_NS`, `POSIX_MQUEUE`, `IPC_NS`, `FHANDLE`, `TMPFS_XATTR`, `TMPFS_POSIX_ACL`, `SQUASHFS`, `BT_BNEP`, `BT_HCIVHCI`, `DMABUF_HEAPS_SYSTEM`, netfilter/crypto. Explicitly **forbids** `CGROUP_DEVICE`, `CGROUP_PIDS` (breaks 6,058 symbol CRCs), `SYSVIPC` (breaks `task_struct` ABI), and disabling `CONFIG_MODULE_SIG_PROTECT` (breaks ~700 symbol CRCs).
- **GKI Protected Exports (`CONFIG_MODULE_SIG_PROTECT`):** Worked around at runtime by `tb330fu_gkiunlock.ko` (kretprobe on `gki_is_module_protected_export()`) only for Wi-Fi/BT; display/GPU never touch protected exports.
- **Verification Tooling:** `extract_kernel_data.py` (recovers IKCONFIG, `System.map`, `Module.symvers` from `boot.img`), `crc-compare.py`, `verify_ko.py`, `loadsim.py`, `cfi_refs.py`.

---

## 5. Boot-Chain Explanation

1. **`vendor_boot` v4 packing (`vendor-boot/build-vendor-boot.sh`):** Copies stock `frag[0]` and `frag[1]` byte-for-byte, builds `frag[2]` with static `init` + `/tb330fu-init` + static `busybox` + `stage1.sh` + 42 vendor `.ko` + 7 custom `.ko`, pads to exact `64 MiB` (`67,108,864` B) with zero AVB footer.
2. **`vendor_cmdline`:** `bootopt=64S3,32N2,64N2 rdinit=/tb330fu-init printk.devkmsg=on log_buf_len=2m cpuidle.off=1 initcall_debug=0 systemd.log_target=kmsg systemd.log_level=info irqaffinity=7 systemd.journald.forward_to_kmsg=1 systemd.journald.max_level_kmsg=info ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf`.
3. **Kernel → `stage1`:** Kernel unpacks all 3 fragments, runs `rdinit=/tb330fu-init`, creates `/dev/null` **before** any `2>/dev/null` redirection (preventing systemd `226/NAMESPACE` failures), loads modules, finds eMMC `p52`, and `switch_root`s to `systemd`.

---

## 6. Device-Tree Analysis (`vendor-boot/make-dtb.sh`)

- Extracts FDT from Android DT table (`0xd7b7ab1e`), applies 4 surgical `fdtput` edits, and repacks:
  1. Adds stub nodes `/mt6370_pmu_dts` (`0x171`) and `/panel@0` (`0x172`) if needed for DTBO overlay matching.
  2. Deletes `dvfsrc-vcore-supply` and `req-vcore` from `/mmc@11230000` and `/mmc@11240000` so `fw_devlink` does not stall `mtk-mmc` probe.
  3. Adds `regulator-always-on` to `/pwrap@1000d000/mt6358-pmic/mt6358regulator/ldo_vdram2` so `regulator_late_cleanup` does not power off DRAM after 30 s.
  4. Disables `/mmc@11240000` (SD) to avoid spurious card-detect interrupts.

---

## 7. Hardware Driver Comparison

- **Display & Backlight:** Reference uses custom `tb330fu_ovl` + `tb330fu_fb` + `simpledrm.ko` on LK's `0x7c8e0000` framebuffer (`1200x1920`, `1216` stride, `90 Hz`, `RIGHT_UP`, `DISP_PWM0` backlight `0x1100e000`), avoiding `mediatek-drm`'s DRAM/EMI/DVFSRC chain. Ours currently relies on stock `mediatek-drm.ko` (untested on device).
- **GPU:** Reference compiles 6.6.30 `panfrost.ko` out-of-tree + `mediatke,ged` stub + `drm_name=mediatek` handoff. Ours uses stock `mali_kbase_mt6768_r49.ko` (no userspace Mali blob).
- **Touchscreen:** Reference loads stock Himax SPI driver + `tb330fu-touchd` (`EVIOCGRAB` → clean uinput `1d6b:0330`). Our physical tablet has `nvt36523n` (`LCM_name=nt36523n_dsi_vdo_tcl_drv` observed in `expdb.bin`).
- **Wi-Fi / BT:** Reference uses `tb330fu_gkiunlock.ko` + Python rewrites of `wmt_loader`/`wmt_launcher` + `nvdata` NVRAM extraction + `tb330fu-btd` pty bridge with `LE_COMMAND_BITS` patch. Ours has `.ko` modules in `rootfs` without `wmt_loader`/`gkiunlock` yet.
- **USB-C NCM:** Reference loads `mt635x-auxadc i2c-mt65xx tcpc_cps8851 aw35615_whole adapter_class charger_class sc8989x_charger rt_pd_manager tcpci_late_sync extcon-mtk-usb` (with `extcon-mtk-usb` **after** `tcpci_late_sync`? Wait—note `docs/05` explicitly says `extcon-mtk-usb` **must** load *before* `tcpci_late_sync` with no sleep, and `tb330fu-otg.sh` handles `usb_role` `none` → `device`!).
- **Audio:** Reference reports audio is **not working yet** (AW883xx I2C3 `-110` timeout).

---

## 8. Stage 1 Comparison

| Aspect | Reference (`vendor-boot/stage1.sh`) | Ours (`boot/stage1.sh`) |
|---|---|---|
| Entrypoint | `rdinit=/tb330fu-init` | `/init` (no `rdinit=` in `vendor_cmdline`) |
| `/dev/null` safety | `rm -f /dev/null; mknod` before any `2>/dev/null` | `make_static_nodes` after `mount` |
| Early modules | Curated 37-module `modules.load.native` | 151-module `modules.load` (or 32-module `USB_DIAG_ONLY`) |
| `INT_POL` | `tb330fu_intpol.ko` (`0x0c53a650`) | Missing |
| Display / console | `tb330fu_con.ko` + `simpledrm.ko` | None |
| Crash/panic log | `tb330fu_blklog.ko` → `expdb` `0x1120000` | None |
| Rootfs expansion | `tb330fu-growfs` in userspace (or `stage1`) | Pre-mount `e2fsck -f -p` + `resize2fs` (verified in QEMU) |

---

## 9. Previous Boot Failure Analysis (Ranked Causes)

1. **Missing `rdinit=/tb330fu-init` + `vendor_cmdline` boot args (`cpuidle.off=1`, `ignore_loglevel`, `printk.devkmsg=on`)** — **HIGH confidence.** Without `rdinit=/tb330fu-init`, stock `boot_a.bin` / `lk` may not invoke our `/init`, explaining why even `stock boot_a + custom vendor_boot_a` left `userdata` at `Mount count: 0`.
2. **DTB `mmc@11230000` `dvfsrc-vcore-supply`/`req-vcore` + missing `ldo_vdram2` `regulator-always-on`** — **HIGH confidence.** `fw_devlink` blocks `mtk-mmc` probe when `dvfsrc` is not loaded, and `regulator_late_cleanup` kills DRAM VDDQ at 30 s.
3. **USB-C OTG/NCM load order & missing `i2c-mt65xx` / `sc8989x_charger` / `rt_pd_manager` + `INT_POL`** — **HIGH confidence.** `extcon-mtk-usb` + `tcpci_late_sync` order/timing and `usb_role` (`none` → `device`) are required for `musb_hdrc` gadget mode; without `INT_POL`, `i2c-mt65xx` causes an IRQ storm.
4. **Absence of early framebuffer console (`tb330fu_con.ko`) and `expdb` ring logger (`tb330fu_blklog.ko`)** — **CONFIRMED.** Left us blind during the Lenovo-logo hang.
5. **Custom kernel `boot.img` vs stock `boot_a.bin` / `boot-debug.img` mismatch** — **MEDIUM confidence.** Even stock `boot_a.bin` failed to reach `userdata` with our `vendor_boot_a`, proving `vendor_boot_a` / `stage1` / DTB was the primary blocker before `boot_a` could even be tested cleanly.

---

## 10. Full Subsystem Comparison Matrix

| # | Subsystem | Reference Implementation | Our Implementation | Difference | Evidence | Recommendation |
|---|---|---|---|---|---|---|
| 1 | Kernel source & version | `kernel/common` `94c1a24cabd5` / ROW074 `6.6.30-gda` | Android 15 `6.6.118-g0393b5aebcd1` (`f9c84f40b6ba`) | `DIFFERENT` | `docs/01-overview.md`, `utsrelease.h` | Keep `6.6.118`, use Strategy B (`boot.img` baseline + minimal fragment) |
| 2 | Kernel configuration | `tb330fu.config` fragment (`CRC`-checked, no `CGROUP_PIDS`/`SYSVIPC`) | `stock.config` + `tb330fu` fragment | `SAME` (goal) / `POTENTIAL DEFECT` | `kernel-config/tb330fu.config` | Run `crc-compare.py` style check & verify baseline boot |
| 3 | GKI compatibility | `tb330fu_gkiunlock.ko` + `extract_kernel_data.py` | `verify-release-artifacts.sh` (344 `.ko` CRCs) | `DIFFERENT` | `docs/02-boot-and-kernel.md` | Adopt `gkiunlock` for Wi-Fi/BT later; keep `CONFIG_MODULE_SIG_PROTECT=y` |
| 4 | Vendor modules | Curated 42 `.ko` from `vendor_ramdisk00` | Full 151 `.ko` in `vendor_ramdisk00` + 326 in rootfs | `DIFFERENT` | `vendor-boot/modules.vendor` | Use curated minimal list in `stage1` |
| 5 | Module dependency ordering | `modules.load.native` (37) + `display` + `extra` + `OTG_MODULES` | `modules.load` (151) / `USB_DIAG_ONLY` (32) | `POTENTIAL DEFECT` | `docs/05-connectivity-usb.md` | Load `extcon-mtk-usb` before `tcpci_late_sync` with no sleep |
| 6 | Device tree | `make-dtb.sh`: strip `dvfsrc-vcore`, `ldo_vdram2` always-on, disable SD | Stock DTB (`chosen/bootargs` unmodified) | `MISSING` | `vendor-boot/make-dtb.sh` | Apply `dvfsrc-vcore` removal + `ldo_vdram2` always-on |
| 7 | Boot image construction | `build-boot.sh` (`--self-test` against stock, 32 MiB padded) | `pack-tb330fu-boot.sh` (`mkbootimg` v4 + `Image.gz`) | `SAME` (format) | `scripts/pack-tb330fu-boot.sh` | Add `--self-test` & baseline boot test |
| 8 | Vendor boot construction | `build-vendor-boot.sh` (`rdinit=/tb330fu-init`, `cpuidle.off=1`, `lsm=bpf`, 64 MiB) | `repack-vendor-boot-v4.py` (no `rdinit=`, unpadded) | `POTENTIAL DEFECT` | `vendor-boot/build-vendor-boot.sh` | Set `rdinit=/tb330fu-init`, `cpuidle.off=1`, `lsm=bpf` |
| 9 | Stage1 initialization | `stage1.sh` + `tb330fu_intpol` + `tb330fu_blklog` + `tb330fu_con` | `boot/stage1.sh` + `e2fsck`/`resize2fs` | `DIFFERENT` | `boot/stage1.sh` | Keep our `resize2fs`; add `intpol`, `blklog`, `fb`/`con` |
| 10 | Firmware loading | `firmware_class.path=/vendor/firmware` + `wmt_loader`/`launcher` | `/vendor/firmware -> /usr/lib/firmware` symlink | `SAME` | `docs/05-connectivity-usb.md` | Keep symlink; add `wmt_loader`/`launcher` for CONNSYS |
| 11 | Display | `tb330fu_ovl` + `simpledrm.ko` + `DISP_PWM0` backlight (`VERIFIED WORKING`) | `mediatek-drm.ko` (`STATICALLY VERIFIED ONLY`) | `DIFFERENT` | `docs/03-display-gpu.md` | Adopt `simpledrm` + `tb330fu_ovl` for reliable bring-up |
| 12 | Touchscreen | Himax SPI + `tb330fu-touchd` (`uinput`) | `NVT36523N` identified (`expdb.bin`) | `DIFFERENT` (panel) | `expdb.bin`, `docs/04-input-keys.md` | Check `nvt36523n` module in `vendor_dlkm` after console/USB works |
| 13 | GPU | Out-of-tree `panfrost.ko` + `ged` stub + Mesa `kmsro` (`VERIFIED WORKING`) | `mali_kbase_mt6768_r49.ko` (`STATICALLY VERIFIED ONLY`) | `DIFFERENT` | `docs/03-display-gpu.md` | Evaluate Panfrost once terminal-first OS is stable |
| 14 | Wi-Fi | `gkiunlock` + `wmt_loader`/`launcher` + `nvdata` NVRAM (`VERIFIED WORKING`) | Modules in rootfs, no loader | `MISSING` | `docs/05-connectivity-usb.md` | Port `wmt_loader`/`launcher` + `nvdata` reader to Arch |
| 15 | Bluetooth | `tb330fu-btd` pty bridge + `LE_COMMAND_BITS` patch | Modules in rootfs, no bridge | `MISSING` | `docs/05-connectivity-usb.md` | Port `tb330fu-btd` after Wi-Fi/WMT works |
| 16 | USB networking | `tb330fu-otg` + `tb330fu-usb-gadget` (NCM + ACM `192.168.7.2`) | `tb330fu-usb-ncm` (`192.168.7.2`) | `DIFFERENT` | `docs/05-connectivity-usb.md` | Fix OTG module order + `usb_role` fallback |
| 17 | Storage | eMMC `p52` (`mtk-mmc.ko`, `dvfsrc-vcore` removed) (`VERIFIED WORKING`) | eMMC `p52` (`mtk-mmc.ko`, `dvfsrc-vcore` present) | `POTENTIAL DEFECT` | `vendor-boot/make-dtb.sh` | Remove `dvfsrc-vcore-supply`/`req-vcore` from DTB |
| 18 | Battery & charging | `sc8989x_charger` + `mm8013` + `upower` drop-in (`VERIFIED WORKING`) | `tb330fu-hwtest` checks | `MISSING` | `docs/05-connectivity-usb.md` | Load charger/fuel-gauge modules in userspace |
| 19 | Audio | `tb330fu-audio.sh` + `spmstub` (`UNKNOWN` / I2C3 `-110` timeout) | Modules in rootfs | `UNKNOWN` | `docs/10-known-issues.md` | Defer until terminal/USB/Wi-Fi work |
| 20 | Root filesystem | Ubuntu 24.04.5 (`build-rootfs.sh` incomplete) | Arch Linux ARM `aarch64` (`build/archarm-rootfs.ext4`, `VERIFIED`) | `DIFFERENT` | `scripts/build-archarm-rootfs.sh` | **Retain our Arch Linux ARM rootfs** |
| 21 | Init system | `systemd` PID 1 (`tb330fu-devd`, `PrivateDevices` drop-ins) | `systemd` PID 1 (`tb330fu-devd`, `tb330fu-hwtest`, `tb330fu-update`) | `SAME` | `scripts/build-archarm-rootfs.sh` | Retain our `systemd` setup + add `CHASSIS=tablet` |
| 22 | Recovery strategy | BROM `mtkclient` + stock `boot-debug`/`vendor_boot-debug` | BROM `mtkclient` (13 backups verified) + Fastboot (`VERIFIED WORKING`) | `SAME` | `docs/journal.md` | Retain our verified BROM + Fastboot recovery |

---

## 11. Architecture Strategy Comparison

| Criterion | Strategy A: Stock GKI Kernel Only | Strategy B: Stock-Derived GKI + Controlled Fragment | Strategy C: Fully Custom Kernel |
|---|---|---|---|
| **Hardware compatibility** | Highest (100% stock ABI) | High (ABI-checked via CRC + `loadsim`) | Low/fragile (many hidden GKI assumptions) |
| **Boot reliability** | Proven on device | High once baseline matches stock | Unverified on `TB330FU` |
| **Development complexity** | Lowest | Moderate | Very high |
| **Driver availability** | All 344 vendor `.ko` loadable | All 344 vendor `.ko` + `PID_NS`/`USER_NS`/`FHANDLE` | Same, if ABI kept |
| **Maintenance burden** | Low | Moderate | High |
| **Long-term independence** | Depends on stock `boot.img` | High (reproducible kernel + Arch rootfs) | Highest |
| **Recovery risk** | Lowest | Low (fast rollback to stock `boot_a`) | Higher |

---

## 12. Recommended Architecture

**Adopt Strategy B (Stock-Derived Kernel with Controlled Modifications) executed in two phases:**
1. **Phase 1 (Immediate Milestone):** Boot **stock `boot_a.bin`** (or `boot-debug.img`) with a fixed `vendor_boot_a` (`rdinit=/tb330fu-init`, DTB `dvfsrc-vcore` + `ldo_vdram2` fixes, `INT_POL` fix, `tb330fu_blklog`, `tb330fu_con`/`simpledrm`, and fixed OTG order) to reach `stage1` → USB-NCM (`192.168.7.2`) → Arch Linux ARM `systemd` (with `PrivateUsers=no` drop-ins where needed on stock GKI).
2. **Phase 2 (Next Milestone):** Switch `boot_a` to our **ABI-verified `6.6.118` custom kernel** (enabling `PID_NS`, `USER_NS`, `POSIX_MQUEUE`, `IPC_NS`, `FHANDLE`, `TMPFS_XATTR`, `TMPFS_POSIX_ACL` without touching `CGROUP_PIDS`/`SYSVIPC`).

---

## 13–15. Component Disposition

- **Retain:** Arch Linux ARM `aarch64` rootfs (`scripts/build-archarm-rootfs.sh`), `tb330fu-hwtest`, `tb330fu-update`, `boot/stage1.sh` pre-mount `e2fsck`/`resize2fs` + emergency shell, `repack-vendor-boot-v4.py`, `scripts/mtkclient-preflight.sh`, and our 13 verified BROM backups.
- **Redesign:** `vendor_boot` DTB patching (remove `dvfsrc-vcore`, set `ldo_vdram2` always-on), `vendor_cmdline` (`rdinit=/tb330fu-init`, `cpuidle.off=1`, `lsm=bpf`, `ignore_loglevel`), `stage1` module list & OTG load order (`extcon-mtk-usb` before `tcpci_late_sync` with no sleep), and early diagnostics (`blklog` + `con`/`simpledrm`).
- **Reuse after compatibility verification:** Reference concepts/modules (`intpol`, `blklog`, `ovl`/`con`/`simpledrm`, `gkiunlock`, `wmt_loader`/`btd`) **ported/compiled against our exact `6.6.118` kernel headers/CRCs** (never copying prebuilt binaries blindly).

---

## 16–18. Risks, Unresolved Questions & Source References

- **Panel difference:** Reference unit has BOE `hx83102j` (Himax SPI); our unit's `expdb.bin` reports `LCM_name=nt36523n_dsi_vdo_tcl_drv` (Novatek `NVT36523N`). Display framebuffer (`0x7c8e0000` via LK) is panel-agnostic, but touchscreen driver will differ.
- **Kernel version difference:** Reference targets `6.6.30-gda`; our tablet runs `6.6.118-gf9c84f40b6ba` / `6.6.118-g0393b5aebcd1`. Every out-of-tree module (`intpol`, `blklog`, `con`, `simpledrm`) must be built against our `6.6.118` `Module.symvers` and checked for kCFI/CRC parity.
- **References:** `research/reference-tb330fu-ubuntu/docs/{01-overview,02-boot-and-kernel,03-display-gpu,04-input-keys,05-connectivity-usb,08-flash-and-recovery,09-build,10-known-issues}.md`, `vendor-boot/{build-vendor-boot.sh,make-dtb.sh,stage1.sh}`, `kernel-config/tb330fu.config`, and `TB330FU-Linux` `docs/journal.md`.
