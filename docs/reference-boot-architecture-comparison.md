# Reference Boot Architecture Comparison — TB330FU-Linux

**Date:** 2026-12-14
**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MT8786V/N / MT6768, Android 15 `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`)
**Status:** Read-only engineering analysis & reset (**no physical flashing, no device writes, no firmware edits, no code modifications**)
**Target Userspace:** Arch Linux ARM (`aarch64`, `systemd`, `build/archarm-rootfs.ext4`) — **retained; not converting to Ubuntu.**

---

## 1. Inspected Reference Repositories & Primary Sources

1. **Reference A — `Barley-Project/tb330fu-ubuntu`**
   - Local checkout: `research/reference-tb330fu-ubuntu/`
   - Commit: `684d207fbe7fc3b8a3d7c704c949055f8787daf9`
   - Inspected files: `README.md`, `docs/01-overview.md`, `docs/02-boot-and-kernel.md`, `docs/08-flash-and-recovery.md`, `docs/09-build.md`, `kernel-config/tb330fu.config`, `vendor-boot/build-vendor-boot.sh`, `vendor-boot/make-dtb.sh`, `vendor-boot/stage1.sh`, `vendor-boot/stage1.conf.in`, `vendor-boot/modules.vendor`, `vendor-boot/modules.load.native`, `vendor-boot/modules.load.display`, `vendor-boot/modules.load.extra`, `scripts/kernel/build-kernel.sh`, `scripts/kernel/build-boot.sh`.

2. **Reference B — `feliksyasnopolski/nevedoma-zverushka`**
   - Local checkout: `research/reference-nevedoma-zverushka/`
   - Commit: `118bf0b66dd99b2456676473f566b1e9aa283f7f`
   - Inspected files: `docs/ARCHITECTURE.md`, `docs/BOOT.md`, `docs/BUILD.md`, `src/boot/init.c`, `src/boot/stage1.sh`, `manifests/modules.load.native`, `scripts/build_vendor_boot.sh`, `scripts/rebuild_vendor_boot.py`.

3. **Local `TB330FU-Linux` Firmware & Build Artifacts Inspected (Read-Only):**
   - `firmware/image/{boot.img,boot-debug.img,vendor_boot.img,vendor_boot-debug.img,dtbo.img}`
   - `firmware-analysis/extracted/kernel-data/{boot,boot-debug}/{config,Module.symvers,exports.json}`
   - `firmware-analysis/extracted/vendor_ramdisk00/lib/modules/{modules.load,modules.dep,*.ko}`
   - `build/tb330fu-kernel/{.config,config.delta,vmlinux.symvers}`, `build/tb330fu-boot/boot.img`, `build/qemu-kernel/.config`
   - `scripts/{build-tb330fu-kernel.sh,pack-tb330fu-boot.sh,pack-stage1-ramdisk.sh,patch-tb330fu-dtb.sh,repack-vendor-boot-v4.py,verify-kernel-abi.py}`
   - `boot/{init.c,stage1.sh}` and `firmware-analysis/generated/{vendor_boot-tb330fu-linux.img,vendor_boot-tb330fu-ref.img}`

---

## 2. Kernel & Firmware Components Used by Working Reference Ports

### Reference A (`Barley-Project/tb330fu-ubuntu`)
- **Bootloader & firmware chain on author's tablet:** Mixed **CN `lk` + CN `dtbo` + ROW `tee` + CN `gz`**, paired with **ROW074** `boot-debug.img` and `vendor_boot-debug.img` (`docs/01-overview.md`, `docs/08-flash-and-recovery.md`).
- **Kernel (`boot` partition):**
  - Default / baseline working kernel: **unmodified stock ROW074 `boot-debug.img`** (`6.6.30-android15-8-gda510ce0fdcf-4k`, referred to as `gda`), **not** production `boot.img` (`g94`, `7,820` exports).
  - Why `boot-debug.img` (`gda`) instead of production `boot.img` (`g94`)? `docs/02-boot-and-kernel.md` documents that `gda` has **`CONFIG_TRIM_UNUSED_KSYMS` disabled** and exports **`15,505` symbols** (vs `7,820` on `g94`), allowing out-of-tree modules (`simpledrm`, `panfrost`, `tb330fu_con`, `tb330fu_blklog`, etc.) to resolve kernel symbols without stripped exports. `docs/08-flash-and-recovery.md` warns: *"gda's `vendor_boot` must never be mixed with g94's standard `boot.img`."*
  - Optional custom kernel (only added later for Waydroid): built from `kernel/common` (`94c1a24cabd5`) using **the `boot-debug.img` config** + `kernel-config/tb330fu.config`, keeping the exact `gda` release string, verified by `crc-compare.py` for **zero export CRC changes** vs `boot-debug`, and repacked via `build-boot.sh` keeping `boot-debug.img`'s **`3,022,350`-byte generic Android ramdisk** and padding to `32 MiB` (`33,554,432` bytes).
  - **Crucial config constraints:** `# CONFIG_DEVTMPFS is not set`, `CONFIG_MODULE_SIG_PROTECT=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SCMVERSION=y`.

### Reference B (`feliksyasnopolski/nevedoma-zverushka`)
- **Firmware chain on author's tablet:** **Pure stock ROW Android 15** (`6.6.82-android15-8-g076ac12bde16-ab13715361-4k`), with pure ROW `lk`, `dtbo`, `tee`, and `gz` (`docs/ARCHITECTURE.md`, `docs/BUILD.md`).
- **Kernel:** Keeps the **Android-derived 6.6.82 kernel** and stock `vendor_boot` v4 metadata/DTB intact (`scripts/rebuild_vendor_boot.py` only swaps `vendor_ramdisk02` `init_boot`).
- **Out-of-tree modules:** Strict **two-gate validation**: split `.BTF` section matching `stock-vmlinux.btf` (`CONFIG_DEBUG_INFO_BTF_MODULES=y` — `docs/BUILD.md` explicitly records that earlier modules without module BTF caused kernel panics on this device) **plus** exact `Module.symvers` CRC closure.
- **No `devtmpfs`:** Uses static early `/dev` nodes in `stage1.sh` followed by `tb330fu-devd.service` + `systemd-udevd` (`docs/ARCHITECTURE.md`).

### Our Current `ZUI 17.0.502` Stock Firmware Inventory (Verified in `firmware/image/`)
Our firmware package (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`) mirrors Reference A/B's split between production and debug images:
- **`firmware/image/boot.img`** (`33,554,432` B): `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`, `ramdisk size: 0`, `CONFIG_TRIM_UNUSED_KSYMS=y`, **`8,961` exported symbols**.
- **`firmware/image/boot-debug.img`** (`33,554,432` B): `6.6.118-android15-8-g0393b5aebcd1-4k`, `ramdisk size: 3,022,350`, `# CONFIG_TRIM_UNUSED_KSYMS is not set`, **`16,163` exported symbols**.
- **`firmware/image/vendor_boot.img` / `vendor_boot-debug.img`**: Android `vendor_boot` v4 with 3 fragments (`frag[0]` platform `171` `.ko` modules, `frag[1]` `recovery`, `frag[2]` `init_boot`), `dtb` (`156,675` B), `bootconfig` (`0` B), `cmdline: bootopt=64S3,32N2,64N2`. All `171` `.ko` modules in `vendor_ramdisk00` carry `vermagic=6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`.

---

## 3. Side-by-Side Architecture Comparison

| Component | Reference A (`tb330fu-ubuntu`) | Reference B (`nevedoma-zverushka`) | Current `TB330FU-Linux` | Match / Risk Assessment |
|---|---|---|---|---|
| **Bootloader / DTBO** | Mixed `CN lk` + `CN dtbo` + `CN gz` + `ROW tee` | Pure `ROW lk` + `ROW dtbo` (`Android 15`) | Pure `ROW lk` + `ROW dtbo` (`ZUI 17.0.502`) | Matches **Ref B**, **NOT Ref A** (`CN lk` DTB/INT_POL workarounds do not automatically apply) |
| **Kernel (`boot_a`)** | Stock `ROW074` **`boot-debug.img`** (`6.6.30-gda`, 15.5k exports) or ABI-exact rebuild of `boot-debug` | Stock `ROW` Android-derived **`6.6.82`** (`g076ac12`) | Tested both stock `boot.img` (`gf9c84f40b6ba`, 8.9k exports) & custom `6.6.118` built from **`stock.config` (`boot.img`)** + `DEVTMPFS=y` + `-g0393b5aebcd1` version string | **MISMATCH:** Custom kernel mixes `boot.img` base config with `boot-debug` release string, enables `DEVTMPFS=y`, drops `CONFIG_MODULE_SCMVERSION=y`, and has **7 CRC diffs + 17 removed symbols vs `boot-debug.img`** |
| **`boot.img` layout** | v4, gzip `Image` + **`3,022,350` B `boot-debug` ramdisk**, padded to `32 MiB` | Stock Android `boot` | Custom `build/tb330fu-boot/boot.img`: v4, `ramdisk=0`, **`15 MiB` unpadded** (`pack-tb330fu-boot.sh`) | Different from `boot-debug.img` (`ramdisk=3,022,350` B, `32 MiB`) |
| **`vendor_boot` v4 layout** | Preserves stock `frag[0]` + `frag[1]`, replaces `frag[2]` (`init_boot`), padded to `64 MiB` | Preserves stock `frag[0]` + `frag[1]`, replaces `frag[2]` (`init_boot`) | Preserves stock `frag[0]` + `frag[1]`, replaces `frag[2]` (`init_boot`), padded to `64 MiB` | **SAME** container design (`repack-vendor-boot-v4.py`) |
| **Kernel cmdline** | `bootopt=64S3,32N2,64N2 rdinit=/tb330fu-init printk.devkmsg=on log_buf_len=2m cpuidle.off=1 ... ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf` | Stock cmdline + overrides `/init` in `frag[2]` | Same as Ref A since commit `5cf3b69` (Stage 23); earlier Stage 21/22 lacked `rdinit=/tb330fu-init` | **FIXED in Stage 23** (Stage 21/22 failed partly due to missing `rdinit=`) |
| **DTB handling** | `make-dtb.sh`: adds CN stubs (`/mt6370_pmu_dts`, `/panel@0`), strips `dvfsrc-vcore`, sets `ldo_vdram2` always-on, disables SD | **Stock ROW DTB unmodified** (`stage1` waits for `mtk-dvfsrc` + `dvfsrc-vcore`) | `patch-tb330fu-dtb.sh`: strips `dvfsrc-vcore`, sets `ldo_vdram2` always-on, disables SD (no CN stubs) | **UNPROVEN MIX:** Our ROW `lk` actually initializes `dvfsrc`/`dramc` (`expdb.bin`: `[DDR Reserve] DCS/DVFSRC success!`), unlike CN `lk` |
| **`INT_POL` (`0x0c53a650`)** | `tb330fu_intpol.ko` (`inv_spi` derived from CN 4.19 vs ROW 6.6) | Not used (pure ROW `lk` + ROW 6.6 `dtbo`) | Ported Ref A's `tb330fu_intpol.ko` with CN's `inv_spi[]` list | **POTENTIAL MISMATCH:** `inv_spi[]` came from CN `dtbo`, not verified against ROW `ZUI 17.0.502` `dtbo` |
| **Early module loading (`stage1`)** | Curated **37 `.ko`** (`modules.load.native`: includes `bootprof`, `mt6397`, `mt6358-regulator`, `mtk_wdt`, `mrdump`, `mcDrvModule`, `ufs-*`) + display (4) + extra (5); **USB-OTG deferred to userspace** | Full **154 `.ko`** (`manifests/modules.load.native`, stock order + `modules.dep` closure) | `boot/stage1.sh` `USB_DIAG_ONLY=1` loaded a partial ~29–32 `.ko` subset **missing `bootprof`, `mt6397`, `mt6358-regulator`, `mtk_dcm`, `mt6768_dcm`**; then `75229d4` removed `mrdump`, `mcDrvModule`, `ufs-*`, breaking `mtk-mmc.ko` `modules.dep` imports | **BROKEN `stage1` MODULE CLOSURE** |
| **Display / console & logging** | `tb330fu_ovl` + `tb330fu_con` + `tb330fu_fb` + `simpledrm` + `tb330fu_blklog` (`expdb`) + `deadman` | Stock DRM/KMS + `pstore` | No framebuffer console (`tb330fu_con`); `tb330fu_blklog` loaded *after* crashing/broken module list (`p44` typo in `stage1.sh:153`) | **BLIND BOOT** — zero on-screen or `expdb` output when early modules fail |
| **`devtmpfs` vs `tb330fu-devd`** | No `devtmpfs`; `stage1` makes `/dev/null` first; `tb330fu-devd` creates nodes | No `devtmpfs`; `stage1` creates static nodes; `tb330fu-devd` creates nodes | `tb330fu-arch.fragment` and `build/qemu-kernel/.config` both turn **`CONFIG_DEVTMPFS=y`** on | **QEMU BLIND SPOT:** `qemu-kernel` masks `no-devtmpfs` bugs (`tmpfs /dev` + `tb330fu-devd`) |
| **Rootfs handoff** | `stage1.sh` mounts `p52` by `LABEL` + `UUID` + `min_sectors`, `switch_root` -> Ubuntu `systemd` | `stage1.sh` mounts `p52` by `11230000.mmc` controller, `switch_root` -> Ubuntu `systemd` | `boot/stage1.sh` runs `e2fsck`/`resize2fs` + `switch_root` -> Arch Linux ARM `systemd`, or `recovery_mode` loop on `/dev/console` | Arch rootfs (`33,135` files, `UUID=7b330f01-...`, `LABEL=TB330FU_ROOT`) valid on host |

---

## 4. Compatibility of Our Android 15 (`ZUI 17.0.502`) Firmware with Reference Architectures

1. **Do NOT mix `ROW074` binaries with `ZUI 17.0.502`:** `ROW074` uses `6.6.30` (`gda510ce0fdcf`), whereas our tablet uses `6.6.118` (`gf9c84f40b6ba` / `g0393b5aebcd1`). Kernel images, `.ko` modules, `dtbo`, and `lk` must never be mixed across firmware builds.
2. **Compatibility with Reference B (`nevedoma-zverushka`):** **Directly compatible conceptually and structurally.** Both are pure ROW Android 15 (`lk` + `dtbo` + `tee` + `gz` + `vendor_boot` v4 with `frag[0]/frag[1]/frag[2]`). Every single module name in `ZUI 17.0.502`'s `151`-module `vendor_ramdisk00/lib/modules/modules.load` exists in Nevedoma's `154`-module list (the 3 extras in Nevedoma — `hqsysfs.ko`, `himax_mmi.ko`, `nvt_36523n.ko` — exist in our `vendor_dlkm/lib/modules/`).
3. **Compatibility with Reference A (`tb330fu-ubuntu`) techniques:**
   - All **37** early `.ko` module names in Barley's `modules.load.native` exist in our `ZUI 17.0.502` `vendor_ramdisk00`.
   - Our `firmware/image/boot-debug.img` (`6.6.118-android15-8-g0393b5aebcd1-4k`, `16,163` exports, `# CONFIG_TRIM_UNUSED_KSYMS is not set`) is the **exact `ZUI 17.0.502` equivalent** of Barley's `ROW074` `boot-debug.img`.
   - `verify-kernel-abi.py` confirms **0 broken imports across all 344 vendor `.ko` modules** against both `firmware/image/boot.img` and `firmware/image/boot-debug.img` (while `boot-debug.img` exposes `7,202` additional symbols needed by out-of-tree modules like `simpledrm` / `panfrost` / `con`).
   - **Important ROW vs CN difference:** Unlike Barley's CN-LK hardware, our tablet runs **ROW `lk` + ROW `dtbo`**. Therefore CN-specific workarounds (`make-dtb.sh` stubs, `tb330fu_intpol.ko`) are **unverified** for `ZUI 17.0.502` and may be unnecessary or harmful if applied blindly.

---

## 5. Most Important Architectural Mismatches & Why Previous Boots Failed

1. **Proven Anchor Fact (from 5-line sleep test `5a608a43`):**
   Stock `boot_a.bin` (`6.6.118-gf9c84f40b6ba`) + `vendor_boot` v4 (`rdinit=/tb330fu-init` + `patch-tb330fu-dtb.sh` + zero `.ko` modules) **booted `lk → kernel → /tb330fu-init → /etc/stage1.sh`** and held steady on the Lenovo logo for ~30–60 s until the hardware watchdog fired.

2. **Why `boot/stage1.sh` failed on every full module attempt:**
   - **Broken hand-curated module list (`USB_DIAG_ONLY=1`):** Omitted essential PMIC/regulator/clock modules (`bootprof.ko`, `mt6397.ko`, `mt6358-regulator.ko`, `mtk_dcm.ko`, `mt6768_dcm.ko`) and attempted to bring up Type-C/OTG USB gadget inside `stage1` instead of deferring OTG to userspace after `switch_root` (Barley `docs/05-connectivity-usb.md` / `stage1.sh`).
   - **Dependency-breaking removal in `75229d4`:** Removing `mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, and `mcDrvModule.ko` violated `ZUI 17.0.502` `modules.dep`, where `mtk-mmc.ko` directly imports symbols from all four.
   - **Mis-copied reference test (`vendor_boot-tb330fu-ref.img`, `62426462`):** Inspection of `frag[2]` confirms Barley's `stage1.sh` was copied to `/stage1.sh` and `stage1.conf` to `/stage1.conf`, leaving `/etc/stage1.sh` as our own broken `boot/stage1.sh` — so Barley's `stage1.sh` was never actually executed.
   - **Silent failure & `/dev/console` recovery loop:** Without `tb330fu_con.ko` (or `blklog` initialized *before* failing modules; line 153 checked `mmcblk0p44` instead of `mmcblk0p6`), `recovery_mode()` read EOF on `/dev/console` and spun until WDT reset.

3. **Custom Kernel Drift (`build/tb330fu-kernel/` + `build/tb330fu-boot/boot.img`):**
   - Built from production `boot.img`'s config while claiming `boot-debug.img`'s release string (`-g0393b5aebcd1-4k`), turning `CONFIG_DEVTMPFS=y` on, losing `CONFIG_MODULE_SCMVERSION=y`, producing **7 CRC mismatches + 17 removed symbols vs `boot-debug.img`**, and packing `boot.img` without the `boot-debug` ramdisk or `32 MiB` padding.
   - **Architectural lesson from both reference ports:** **Do not introduce a custom kernel during initial bring-up.** Both Barley and Nevedoma boot their native Linux userspace on the stock Android 15 kernel (`boot-debug.img` / stock `boot.img`) first, and only rebuild the kernel after `stage1` → eMMC rootfs → `systemd` → USB/console are proven working.

---

## 6. Recommended Smallest Host-Side Experiment (No Physical Flashing)

**Objective:** Prove completely on the host (zero tablet writes) that our Arch Linux ARM rootfs (`build/archarm-rootfs.ext4`) and `systemd` runtime can boot cleanly through the exact no-`devtmpfs` `vendor_boot` `stage1` → `switch_root` → `tb330fu-devd` architecture used by both reference ports, and validate the exact `ZUI 17.0.502` module closure against stock `boot-debug.img` and `boot.img`.

**Experiment (2 host-only parts, zero tablet risk):**
1. **Part A — Exact `ZUI 17.0.502` Static Module Load Simulation (`loadsim` equivalent):**
   Run a Python host check against `firmware-analysis/extracted/kernel-data/boot/exports.json` (`8,961`), `boot-debug/exports.json` (`16,163`), and `firmware-analysis/extracted/vendor_ramdisk00/lib/modules/modules.dep` to verify complete dependency + CRC + `CONFIG_MODULE_SIG_PROTECT` closure for:
   - Candidate 1: `ZUI 17.0.502` `modules.load` (pure Nevedoma ROW baseline, unmodified stock ROW DTB, no `intpol`, no OTG in `stage1`), and
   - Candidate 2: Barley's `37`-module `modules.load.native` subset mapped to `ZUI 17.0.502` modules + `modules.dep` closure.
2. **Part B — No-`devtmpfs` QEMU Boot of Arch Linux ARM via `vendor_boot` `frag[2]`:**
   Notice `build/qemu-kernel/.config` currently sets `CONFIG_DEVTMPFS=y`, which masks `/dev` initialization bugs that occur on stock GKI (`# CONFIG_DEVTMPFS is not set`). Rebuilding **only the QEMU test kernel** with `# CONFIG_DEVTMPFS is not set` (never flashed to tablet) and booting a copy of `build/archarm-rootfs.ext4` using the extracted `vendor_ramdisk02` (`rdinit=/tb330fu-init ... lsm=bpf`) establishes on the host that:
   - `/dev/null` is created as a character device before any shell redirection (`PrivateDevices=yes` services do not fail with `226/NAMESPACE`),
   - `stage1` `e2fsck`/`resize2fs` + `switch_root` starts Arch `systemd` PID 1 cleanly,
   - `tb330fu-devd.service` + `systemd-udevd` create all `/dev` nodes without `devtmpfs`, and
   - Arch Linux ARM reaches `multi-user.target` / login cleanly under `lsm=bpf`.

**Requires physical flashing?** **No — 100% host-side.**
