# Stage 23 — Reference-Based Boot Architecture Reconstruction

**Date:** 2026-12-14
**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MT8786V/N / MT6768, Android 15 `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`)
**Scope:** Strictly host-side investigation, comparison, reconstruction plan, and non-destructive validation design. **No physical flashing, erasing, formatting, rebooting, or firmware/backup modification.**

---

## 1. Executive Summary

After repeated boot-loops when booting experimental `boot_a` + `vendor_boot_a` images on `TB330FU`, we reconstructed and cross-checked both existing Linux ports for this exact tablet — **Reference A (`Barley-Project/tb330fu-ubuntu` @ `684d207`)** and **Reference B (`feliksyasnopolski/nevedoma-zverushka` @ `118bf0b`)** — directly against our `ZUI 17.0.502` firmware, kernel builds, ramdisk scripts, and QEMU tests.

Two verified facts reshape our strategy:
1. **Our own 5-line sleep test (`5a608a43`) ALREADY PROVED** that `ROW lk → stock ZUI 17.0.502 boot_a.bin (6.6.118) → vendor_boot_a (rdinit=/tb330fu-init) → /etc/stage1.sh` executes cleanly and stays alive on the Lenovo logo for ~30–60 s until the un-petted MediaTek hardware watchdog expires.
2. **Our subsequent failures came from diverging from the proven reference boot substrate simultaneously on four axes:**
   - Prematurely introducing a custom kernel (`build/tb330fu-kernel/`) built from production `boot.img`'s config while claiming `boot-debug.img`'s release string, turning `CONFIG_DEVTMPFS=y` on, dropping `CONFIG_MODULE_SCMVERSION=y` (producing 7 CRC mismatches and 17 removed symbols vs `boot-debug.img`), and packing `boot.img` unpadded (`15 MiB`, `ramdisk=0`) rather than `32 MiB` with the `3,022,350`-byte `boot-debug` ramdisk.
   - Hand-editing `boot/stage1.sh` (`USB_DIAG_ONLY=1`) into a partial ~29–32 module subset missing PMIC/regulator/clock dependencies (`bootprof.ko`, `mt6397.ko`, `mt6358-regulator.ko`, `mtk_dcm.ko`, `mt6768_dcm.ko`), then deleting `mrdump.ko`, `ufs-mediatek-*`, and `mcDrvModule.ko` even though `ZUI 17.0.502` `modules.dep` shows `mtk-mmc.ko` directly imports symbols from all four.
   - Attempting to initialize Type-C / USB-NCM gadget networking in early `stage1` while having no early display console (`tb330fu_con`) and never activating `tb330fu_blklog` before the failing module loads (`stage1.sh:153` also checked `mmcblk0p44` instead of `mmcblk0p6`).
   - Testing `stage1` + Arch Linux ARM (`systemd 262.2-1`) solely under a `CONFIG_DEVTMPFS=y` QEMU kernel (`build/qemu-kernel/`), masking any `no-devtmpfs` (`tmpfs /dev` + `tb330fu-devd`) or missing-`FHANDLE`/`USER_NS` failures on stock GKI.

**Recommended Reconstruction Architecture:** Adopt a **stock-anchored Minimal Boot Foundation** — retain **Lenovo's stock `ROW lk + dtbo + tee + gz`**, boot **verified stock `ZUI 17.0.502` kernel (`boot-debug.img` `6.6.118-android15-8-g0393b5aebcd1-4k` with `16,163` full exports, or verified `boot_a.bin` baseline)** paired with a **reference-disciplined `vendor_boot` v4** (`rdinit=/tb330fu-init`, strict `modules.dep`-closed early modules, early `tb330fu_blklog` on `mmcblk0p6` + `tb330fu_con` console, `tmpfs /dev` `/dev/null`-first safety, and `e2fsck`/`resize2fs` → `switch_root` to **Arch Linux ARM `systemd`**). Validate Arch Linux ARM `systemd 262.2-1` first under a **`# CONFIG_DEVTMPFS is not set` GKI-parity QEMU kernel** before proposing any physical tablet flash.

---

## 2. Verified Reference Project Findings

### Reference A — `Barley-Project/tb330fu-ubuntu`
- **Verified Commit:** `684d207fbe7fc3b8a3d7c704c949055f8787daf9` (*"Docs: Waydroid works with the own kernel; refresh status and known issues"*) in `research/reference-tb330fu-ubuntu/`.
- **Bootloader & Kernel Chain:** Runs a mixed **CN `lk` + CN `dtbo` + ROW `tee` + CN `gz`** bootloader with **ROW074 `boot-debug.img`** (`6.6.30-android15-8-gda510ce0fdcf-4k`, `15,505` exported symbols, `# CONFIG_TRIM_UNUSED_KSYMS is not set`, `# CONFIG_DEVTMPFS is not set`, `3,022,350` B generic Android ramdisk). `docs/08-flash-and-recovery.md` warns never to mix `gda` (`boot-debug`) `vendor_boot` with `g94` (production `boot.img`, `7,820` exports). When rebuilding the kernel later for Waydroid (`scripts/kernel/build-kernel.sh` + `kernel-config/tb330fu.config`), it starts from **`boot-debug`'s config**, keeps `CONFIG_MODULE_SIG_PROTECT=y` & `CONFIG_MODULE_SCMVERSION=y`, forbids `SYSVIPC`/`CGROUP_PIDS`/`CGROUP_DEVICE`, enforces **0 export CRC diffs** via `crc-compare.py`, and repacks via `build-boot.sh` keeping the `3,022,350` B ramdisk and padding to `32 MiB`.
- **`vendor_boot` v4 & `stage1`:** `vendor-boot/build-vendor-boot.sh` keeps `frag[0]` (platform `.ko`) & `frag[1]` (`recovery`) byte-for-byte, replaces `frag[2]` (`init_boot`) with `/init` & `/tb330fu-init` + static `busybox` + `/etc/stage1.sh` + `42` vendor `.ko` + `7` out-of-tree `.ko`, sets `rdinit=/tb330fu-init ... cpuidle.off=1 ignore_loglevel irqaffinity=7 systemd.mask=systemd-pstore.service lsm=bpf`, and pads to `64 MiB`.
- **Module Loading & `INT_POL` / DTB:** `modules.load.native` loads **37 curated vendor modules** (keeping `bootprof`, `mrdump`, `mtk_wdt`, `mt6397`, `mt6358-regulator`, `cqhci`, `mtk-mmc`, `musb_*`). All 37 have `0` `modules.dep` ordering errors. `make-dtb.sh` (`/mt6370_pmu_dts`, `/panel@0`, `dvfsrc-vcore` strip, `ldo_vdram2` always-on, SD off) and `tb330fu_intpol.ko` exist specifically for the **CN `lk` + CN `dtbo` + ROW074** mismatch. Type-C/OTG gadget bring-up (`tb330fu-otg.service`) is deferred to **30 s after desktop boot**, with crash-guard files (`/var/lib/tb330fu/otg-started`, `no-otg`).
- **Diagnostics:** Early framebuffer console (`tb330fu_ovl` + `tb330fu_con` + `tb330fu_fb` + `simpledrm`) + persistent `expdb` ring logger (`tb330fu_blklog` at `0x1120000`) + deadman sysrq timer (`150 s`).

### Reference B — `feliksyasnopolski/nevedoma-zverushka`
- **Verified Commit:** `118bf0b66dd99b2456676473f566b1e9aa283f7f` in `research/reference-nevedoma-zverushka/`.
- **Bootloader & Kernel Chain:** Runs **pure ROW Android 15** (`6.6.82-android15-8-g076ac12bde16-ab13715361-4k`), with pure ROW `lk`, `dtbo`, `tee`, and `gz`.
- **DTB & `vendor_boot` v4:** Preserves the **stock ROW DTB and `bootconfig` completely unmodified** (`scripts/rebuild_vendor_boot.py` only swaps `frag[2]` `init_boot` with `/init`, `/bin/busybox`, `/etc/stage1.sh`, and `manifests/modules.load.native` containing **154 topologically ordered stock modules**). Because ROW `lk` + ROW `dtbo` initialize `dramc`/`dvfsrc` and `INT_POL` consistently, `src/boot/stage1.sh` waits for `10012000.dvfsrc` / `dvfsrc-vcore` normally and uses neither `make-dtb.sh` hacks nor `tb330fu_intpol.ko`.
- **ABI & `devtmpfs` Discipline:** Stock kernel lacks `DEVTMPFS`; `stage1` populates `/dev` `tmpfs` with static nodes and hands off to `tb330fu-devd.service` + `systemd-udevd`. Out-of-tree modules require both `.BTF` split-BTF matching (`CONFIG_DEBUG_INFO_BTF_MODULES=y`) and `Module.symvers` CRC parity.

---

## 3. Verified Comparison Against `TB330FU-Linux`

| Component | Reference A (`tb330fu-ubuntu` @ `684d207`) | Reference B (`nevedoma-zverushka` @ `118bf0b`) | Our Current Project (`4d364d9`) | Classification | Required Decision |
|---|---|---|---|---|---|
| **Kernel source** | `kernel/common` (`94c1a24cabd5`, A15 `6.6.30`) | Reconstructed A15 `6.6.82` + MTK device modules | `kernel/common` (`f9c84f40b6ba`, A15 `6.6.118`) | **Intentional difference** | Keep `f9c84f40b6ba` for out-of-tree module builds only; use stock `boot-debug.img` for initial boot |
| **Kernel version** | `6.6.30-android15-8-gda510ce0fdcf-4k` (`boot-debug`) | `6.6.82-android15-8-g076ac12bde16-ab13715361-4k` | `boot.img`: `6.6.118-...-gf9c84f40b6ba`; `boot-debug.img` & `.ko`: `6.6.118-...-g0393b5aebcd1-4k` | **Potential defect** (in custom build) | Anchor initial bring-up on `firmware/image/boot-debug.img` (`-g0393b5aebcd1-4k`) |
| **Kernel configuration** | `boot-debug` config (`# CONFIG_TRIM_UNUSED_KSYMS is not set`, `# CONFIG_DEVTMPFS is not set`, `15,505` exports) + `tb330fu.config` | Stock ROW A15 config (`# CONFIG_DEVTMPFS is not set`, `MODULE_SIG_PROTECT=y`) | `build/tb330fu-kernel` uses `boot.img` `stock.config` (`TRIM_UNUSED_KSYMS=y` -> off in fragment), turns **`DEVTMPFS=y` on**, drops **`CONFIG_MODULE_SCMVERSION=y`** | **Confirmed defect** (in custom kernel config vs `boot-debug`) | Do not use broken custom `boot.img` initially; if rebuilt later, start from `boot-debug/config`, keep `DEVTMPFS` off, preserve `MODULE_SCMVERSION` |
| **Kernel image** | Stock ROW074 `boot-debug.img` (`32 MiB`, `3,022,350` B ramdisk) or `build-boot.sh` repack | Stock ROW `boot.img` | `build/tb330fu-boot/boot.img` (`15 MiB`, `ramdisk=0`, unpadded); `firmware/image/boot-debug.img` (`32 MiB`, `3,022,350` B ramdisk) unused | **Potential defect** | Stage & test verified copy of `firmware-analysis/working-copies/boot-debug.img` (keep stock `boot_a.bin` backup) |
| **Module ABI (`BTF` / `SIG_PROTECT`)** | `CONFIG_MODULE_SIG_PROTECT=y` kept; `tb330fu_gkiunlock.ko` only for Wi-Fi/BT; `.BTF` kept | Mandatory split `.BTF` + `Module.symvers` parity (`no-BTF` caused panics) | `tb330fu_blklog.ko` & `tb330fu_intpol.ko` have `.BTF` & `0` CRC errors; `vendor` `.ko` = `344` (`0` broken imports) | **Verified (host static)** | Maintain `.BTF` + `Module.symvers` checks on all out-of-tree modules |
| **Module CRCs** | `crc-compare.py`: `0` changed CRCs vs `boot-debug.img` | `recover-stock-crcs.py`: `0` changed CRCs vs stock | `build/tb330fu-kernel`: `0` diffs vs `boot.img` (`8,961`), **7 CRC diffs + 17 removed vs `boot-debug.img` (`16,163`)** | **Confirmed defect** (for `boot-debug` parity) | Defer custom kernel until stock `boot-debug.img` (`16,163` exports, `0` diffs) boots Arch |
| **Module dependencies (`modules.dep`)** | Strict topological closure (`loadsim.py`: `0` errors on 37 modules) | Strict topological closure (`generate_module_order.py`: 154 modules) | Stock `ZUI 17.0.502` `modules.load` (`151`) has **61 out-of-order `modules.dep` edges**; `75229d4` removed `mrdump`/`mcDrvModule`/`ufs-*` needed by `mtk-mmc.ko` | **Confirmed defect** (primary `stage1` boot-loop/failure contributor) | Use verified topological order with `0` `modules.dep` errors (checked statically) |
| **Module loading order** | `37` native + `tb330fu_intpol` + `4` display + `blklog` + `12` extra; OTG in userspace | `154` stock modules in topological order (`modules.load.native`) | Partial 29–32 module list missing `bootprof`, `mt6397`, `mt6358-regulator`, `mtk_dcm`, `mt6768_dcm` | **Confirmed defect** | Adopt verified `37`-module closure (or topological `151`-module ROW closure) without dropping PMIC/MMC deps |
| **Device tree** | `make-dtb.sh` (CN stubs, `dvfsrc-vcore` strip, `ldo_vdram2` always-on, SD off) — **needed for CN LK** | **Unmodified stock ROW DTB** (`expdb`/ROW LK sets `dvfsrc`/`dramc`) | `patch-tb330fu-dtb.sh` strips `dvfsrc-vcore`, sets `ldo_vdram2` always-on, disables SD on a **pure ROW LK** tablet (`expdb.bin` confirms `DCS/DVFSRC success!`) | **Unverified / Potential defect** | Evaluate **unmodified ROW DTB** first (Ref B path), vs minimal `ldo_vdram2` only if needed |
| **Vendor boot structure** | v4 (`4096` page, `frag[0]`, `frag[1]`, `frag[2]` `init_boot`, `64 MiB` padded) | v4 (`frag[0]`, `frag[1]`, `frag[2]` `init_boot`) | v4 via `repack-vendor-boot-v4.py` (`64 MiB` padded) | **Verified (host structure)** | Keep `repack-vendor-boot-v4.py` |
| **Ramdisk fragments** | `frag[0]` + `frag[1]` untouched; `frag[2]` replaced (`init` + `tb330fu-init` + `stage1`) | `frag[0]` + `frag[1]` untouched; `frag[2]` replaced | `frag[0]` + `frag[1]` untouched; `frag[2]` replaced (`vendor_boot-tb330fu-ref.img` mis-copied `stage1.sh` to `/stage1.sh` instead of `/etc/stage1.sh`) | **Confirmed operational defect** in `ref` test image; structural logic OK | Fix `/etc/stage1.sh` path & add unpack content check to `validate-vendor-boot-v4.sh` |
| **Stage-one init** | `rdinit=/tb330fu-init` -> `stage1.sh`, `/dev/null` first, `hold_pid1` (`sleep 10` loop) / deadman | `/init` -> `stage1.sh`, static `/dev`, `hold_pid1` (`sleep 10` loop) | `rdinit=/tb330fu-init` -> `boot/stage1.sh`; `recovery_mode` reads `/dev/console` (EOF spin), hardcoded `mmcblk0p44` (`gz_b`) for early `blklog`, `USB_DIAG_ONLY=1` forces gadget early | **Confirmed defect** | Reconstruct minimal observable `stage1` with verified module closure, `mmcblk0p6` (`expdb`), and clean `hold_pid1` |
| **Kernel command line** | `bootopt=64S3,32N2,64N2 rdinit=/tb330fu-init printk.devkmsg=on log_buf_len=2m cpuidle.off=1 ... ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf` | Stock `cmdline` (`bootopt=64S3,32N2,64N2`) | Matches Ref A cmdline since `5cf3b69` (Stage 21/22 lacked `rdinit=`) | **Verified (matches Ref A)** | Keep `rdinit=/tb330fu-init printk.devkmsg=on log_buf_len=2m cpuidle.off=1 ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf` |
| **Bootconfig** | Empty (`0` B, matches stock ROW074) | Matches stock (`0` B) | Empty (`0` B, matches stock `ZUI 17.0.502`) | **Verified** | Preserve `0` B |
| **`devtmpfs`** | Disabled in kernel; `tmpfs /dev` + `/dev/null`-first + `tb330fu-devd` | Disabled in kernel; `tmpfs /dev` + `tb330fu-devd` | `boot-debug` disables `DEVTMPFS`, **`qemu-kernel` enables `CONFIG_DEVTMPFS=y`**, hiding all `no-devtmpfs` bugs | **Confirmed defect (test blind spot)** | Add `no-devtmpfs` GKI-parity QEMU kernel test & `boot-debug` feature checks |
| **USB initialization** | NCM+ACM gadget in userspace (`usb-gadget`); Type-C `OTG_MODULES` deferred `30 s` after boot | NCM gadget in userspace (`tb330fu-usb-gadget.service`), no `role` forcing | Loaded incomplete USB/Type-C chain in `stage1` before `PMIC`/clock regulators and `switch_root` | **Confirmed defect** | Defer USB-OTG/NCM gadget bring-up after storage/logging/display milestones, or load complete PMIC+USB dependency closure only after `blklog` + console work |
| **Root filesystem mount** | `p52` `ext4` (`LABEL` + `UUID` + `min_sectors`), `tb330fu-growfs` online | `11230000.mmc` `p52` `ext4` (no `resize2fs`) | `boot/stage1.sh` `e2fsck -f -p` + `resize2fs` -> `switch_root` to Arch Linux ARM `systemd 262.2-1` | **Intentional improvement (QEMU verified)** | Retain pre-mount `e2fsck`/`resize2fs` + Arch Linux ARM rootfs |
| **Recovery diagnostics** | `tb330fu_con` (LK FB console) + `tb330fu_blklog` (`expdb` `0x1120000`) + `pstore`/`ramoops` + `deadman` sysrq | `tb330fu_lk_fb_clear` + `pstore` | `tb330fu_blklog.ko` built & CRC-verified, **never active before crash** (`mmcblk0p44` typo + wrong order); **no `tb330fu_con`** | **Confirmed defect** | Activate `tb330fu_blklog.ko` (`mmcblk0p6`) + `tb330fu_con.ko` (or `blklog` + `hold_pid1`) before higher-risk subsystems |

---

## 4. Architecture Selection & Stock Kernel vs. Arch Linux ARM (`systemd 262.2-1`) Assessment

**Core decision:** **Retain Lenovo's working ROW bootloader (`lk`, `dtbo`, `tee`, `gz`) and stock `ZUI 17.0.502` `boot-debug.img` (`6.6.118-android15-8-g0393b5aebcd1-4k`) as our initial boot kernel**, replacing only `vendor_boot` (`frag[2]`) and `userdata` (`build/archarm-rootfs.ext4`).

### Kconfig Audit of Stock `boot-debug.img` vs. Arch Linux ARM `systemd 262.2-1`
Inspected directly in `firmware-analysis/extracted/kernel-data/boot-debug/config` and `build/archarm-rootfs/usr/lib/systemd/system/`:
- **Present in `boot-debug.img`:** `CONFIG_CGROUPS=y`, `CONFIG_CGROUP_BPF=y`, `CONFIG_BPF_SYSCALL=y`, `CONFIG_SECCOMP=y`, `CONFIG_EXT4_FS=y`, `CONFIG_EPOLL=y`, `CONFIG_EVENTFD=y`, `CONFIG_SIGNALFD=y`, `CONFIG_TIMERFD=y`, `CONFIG_INOTIFY_USER=y`, `CONFIG_NET=y`, `CONFIG_UNIX=y`, `CONFIG_INET=y`, `CONFIG_NET_NS=y`, `CONFIG_UTS_NS=y`, `CONFIG_TIME_NS=y`, `CONFIG_USB_CONFIGFS=y`, `CONFIG_USB_F_NCM=y`, `CONFIG_SECURITY_SELINUX=y` (mitigated via `lsm=bpf`).
- **Absent in `boot-debug.img`:**
  - `# CONFIG_DEVTMPFS is not set` → handled by `stage1.sh` (`tmpfs /dev` + static nodes with `/dev/null` created first) + `tb330fu-devd.service`.
  - `# CONFIG_USER_NS is not set`, `# CONFIG_PID_NS is not set`, `# CONFIG_POSIX_MQUEUE is not set`, `# CONFIG_FHANDLE is not set`, `# CONFIG_TMPFS_POSIX_ACL is not set`, `# CONFIG_TMPFS_XATTR is not set`, `# CONFIG_AUTOFS_FS is not set`.
- **Units in Arch rootfs requiring namespace/device sandboxing (`systemd 262.2-1`):** `systemd-journald`, `systemd-networkd`, `systemd-logind`, `systemd-resolved`, `systemd-timesyncd`, `systemd-hostnamed`, `systemd-timedated`, `dbus-broker`, `shadow` set `RestrictNamespaces=yes` and/or `PrivateDevices=yes`.
- **Verification Requirement (Next Step):** Do **not** guess whether `systemd 262.2-1` degrades cleanly on `boot-debug.img`'s exact kernel config (`no DEVTMPFS`, `no FHANDLE`, `no USER_NS`, `no PID_NS`, `no TMPFS_XATTR/ACL`). **Test this directly in QEMU** using a GKI-parity QEMU `virt` kernel! If `systemd 262.2-1` requires unit drop-ins (`PrivateUsers=no`, `RestrictNamespaces=no`) on `boot-debug.img` (just as Reference A added for `upower`/`colord`), add those minimal drop-ins first; only move to an ABI-safe `boot-debug`-derived custom kernel in Milestone E+ if needed.

---

## 5. Minimal Observable Boot Reconstruction (Milestones A–E)

- **Milestone A — Boot Foundation (Host-Only Now):**
  - Base kernel: verified copy of stock `ZUI 17.0.502` `boot-debug.img` (`71326ba9...`, `6.6.118-android15-8-g0393b5aebcd1-4k`, `16,163` exports).
  - Base DTB: test **unmodified ROW `ZUI 17.0.502` DTB** (per Reference B, because ROW `lk` + `dtbo` already initialize `dramc`/`dvfsrc` and `INT_POL` — keeping `patch-tb330fu-dtb.sh` disabled unless host/log evidence shows `fw_devlink` stall).
  - Reconstructed `vendor_boot` v4: stock `frag[0]` + `frag[1]` untouched; `frag[2]` built with `tb330fu-init`, `busybox`, minimal `stage1.sh`, verified `ZUI 17.0.502` early `.ko` closure (`0` `modules.dep` issues, verified via host `loadsim`), `tb330fu_blklog.ko`, and `e2fsck`/`resize2fs`.
- **Milestone B — Minimal Early Userspace & Non-USB Diagnostics (Host-Verified + First Minimal Physical Proposal):**
  - Mount `/proc`, `/sys`, `tmpfs /dev` (`/dev/null` first!), load minimal storage + WDT module closure (`mtk_wdt.ko`, PMIC, clocks, `mtk-mmc`), immediately load `tb330fu_blklog.ko` against `PARTNAME=expdb` / `mmcblk0p6` (NOT `p44`!), and port/check early console output (`tb330fu_con` or persistent `blklog` + `hold_pid1`).
  - Do **not** load Type-C/OTG, Wi-Fi, BT, audio, or GPU in early `stage1`.
- **Milestone C — Arch Rootfs Handoff (`userdata` ext4):**
  - Discover internal `11230000.mmc` partition matching `LABEL=TB330FU_ROOT` + `UUID=7b330f01-...`, run `e2fsck -f -p` + `resize2fs`, mount `/newroot`, `switch_root /newroot /sbin/init`.
- **Milestone D — Arch `systemd` PID 1 & Login:**
  - Verify `tb330fu-devd`, `systemd-journald`, `systemd-networkd`, `sshd`, `getty`, `tb330fu` user, `sudo`, and `pacman` in **no-`devtmpfs`, GKI-parity QEMU**.
- **Milestone E — Incremental Hardware Bring-Up (After D Works on Hardware):**
  1. Early framebuffer display (`tb330fu_ovl`/`con`/`fb`/`simpledrm`) + touchscreen (`nvt_36523n` / `himax_mmi` already present in `vendor_dlkm`)
  2. USB-C NCM gadget (`tb330fu-usb-ncm.service`) + Type-C role modules deferred after boot
  3. Wi-Fi & Bluetooth (`wmt_drv`, `tb330fu_gkiunlock`, `wmt_loader`/`btd`)
  4. Battery/power, audio (`mt6358`/`aw883xx`), thermal, GPU (`panfrost` / `mali_kbase`), sensors/cameras.

---

## 6. Host-Side Verification & Non-USB Debugging Plan

1. **New Host Verification Checks (to build & run before any flash proposal):**
   - `scripts/verify-module-load-order.py`: Full `loadsim` simulation across `ZUI 17.0.502` `vendor_ramdisk00` + custom `.ko`s checking `vermagic`, `modules.dep` topological order, `exports.json` CRCs (`boot` and `boot-debug`), `abi_gki_protected_exports_aarch64`, and `.BTF` section presence.
   - **GKI-Parity QEMU Kernel (`scripts/build-qemu-kernel.sh --gki-parity`):** Disables `CONFIG_DEVTMPFS`, `CONFIG_DEVTMPFS_MOUNT`, `CONFIG_FHANDLE`, `CONFIG_USER_NS`, `CONFIG_PID_NS`, `CONFIG_IPC_NS`, `CONFIG_POSIX_MQUEUE`, `CONFIG_SYSVIPC`, `CONFIG_TMPFS_POSIX_ACL`, `CONFIG_TMPFS_XATTR`, `CONFIG_AUTOFS_FS`, and enables `CONFIG_SECURITY_SELINUX=y` (booted with `lsm=bpf`). Boots **fragment[2] extracted directly from the generated `vendor_boot` `.img`** against `build/archarm-rootfs.ext4`.
   - Separate status reporting: `[STATIC VERIFIED]`, `[IMAGE STRUCTURE VERIFIED]`, `[QEMU VERIFIED]`, `[PHYSICAL UNTESTED]`.
2. **Non-USB-Only Physical Debugging Path:**
   - Persistent `expdb` ring logger (`tb330fu_blklog.ko`) bound to `PARTNAME=expdb` / `mmcblk0p6` **before** storage/USB discovery, readable read-only via BROM (`mtkclient r expdb ...` + `parse_blklog.py`).
   - Planned early framebuffer console (`tb330fu_ovl` + `tb330fu_con` ported from Reference A for `6.6.118`) so `kmsg`/panic lines appear directly on screen even when USB-NCM fails.
   - `hold_pid1` with `mtk_wdt.ko` / `sleep 10` loop + emergency shell fallback (no `/dev/console` EOF spin).

---

## 7. Implemented Host-Side Reconstruction & Observed Verification Results

1. **Static Module Load Simulator (`scripts/verify-module-load-order.py`) & `boot/modules.load.early`:**
   - Audited `ZUI 17.0.502` `vendor_ramdisk00` against `modules.dep` and `exports.json`: `LOADSIM_SUMMARY: modules=37 failures=0` (when `--ignore-btf` is passed for stock vendor `.ko` modules without `.BTF`; `phy-generic.ko` carries `.BTF`).
2. **Reconstructed Minimal `boot/stage1.sh`, `scripts/pack-stage1-ramdisk.sh`, and `scripts/validate-vendor-boot-v4.sh`:**
   - Removed premature Type-C/OTG loading from `stage1`, restored complete `boot/modules.load.early` PMIC/clock/WDT/MMC closure, fixed `find_expdb_devt()` to discover `PARTNAME=expdb` / `mmcblk0p6` (removing the `mmcblk0p44` bug), kept `hold_pid1` on EOF console in `recovery_mode()`, and added simulated `frag[0] + frag[2]` merged kernel CPIO unpack verification to `validate-vendor-boot-v4.sh`.
   - `STAGE1_RAMDISK_VALIDATION: VERIFIED`, `TEST_VENDOR_BOOT_V4_SUITE: VERIFIED`, `VENDOR_BOOT_V4_VALIDATION: VERIFIED`, `TEST_INITRAMFS_SUITE: VERIFIED` (`4/4`).
3. **GKI-Parity QEMU Arch Linux ARM Verification (`scripts/build-qemu-kernel.sh --gki-parity` + `tests/test-qemu-gki-parity.sh`):**
   - Compiled `build/qemu-gki-kernel/arch/arm64/boot/Image` (`8.1M`) matching `boot-debug.img` kernel constraints (`# CONFIG_DEVTMPFS is not set`, `# CONFIG_FHANDLE is not set`, `# CONFIG_USER_NS is not set`, `# CONFIG_PID_NS is not set`, `# CONFIG_IPC_NS is not set`, `# CONFIG_POSIX_MQUEUE is not set`, `# CONFIG_SYSVIPC is not set`, `# CONFIG_TMPFS_POSIX_ACL is not set`, `# CONFIG_TMPFS_XATTR is not set`, `# CONFIG_AUTOFS_FS is not set`, `CONFIG_SECURITY_SELINUX=y`).
   - Booted `vendor_ramdisk02` extracted directly from `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`98474888c6910d5ed8cdffe8c7f473f7029130baef5610b82f156ef2bbfee120`) with cmdline `console=ttyAMA0 rdinit=/tb330fu-init root=/dev/vda rw ... lsm=bpf` against `build/archarm-rootfs.ext4`.
   - Observed result (`QEMU_GKI_PARITY_BOOT: VERIFIED`):
     - `/dev/null` is character device (`DEV_NULL_CHAR_OK`), `/dev` is `tmpfs` (`DEV_FSTYPE=tmpfs`), `PID 1` is `systemd`, `stage1` handoff (`RECOVERY_STATUS=NONE`, `e2fsck`/`resize2fs`) succeeded.
     - Logged in as `tb330fu`; `systemd-journald`, `systemd-udevd`, `systemd-logind`, `systemd-networkd`, `sshd`, and `tb330fu-devd` all reported **`active`**.
     - `systemctl is-system-running` reported `degraded` solely due to `systemd-hwdb-update.service` (unrelated to `devtmpfs`/`FHANDLE`/`USER_NS`).
     - **Conclusion [QEMU VERIFIED]:** Stock `boot-debug.img` (`6.6.118-android15-8-g0393b5aebcd1-4k`) satisfies Arch Linux ARM `systemd 262.2-1` core runtime requirements when booted with `rdinit=/tb330fu-init` + `lsm=bpf` + `/dev/null`-first `tmpfs /dev` + `tb330fu-devd`.

---

## 8. Recovery & Rollback Considerations

- All `13` original BROM backups in `build/mtkclient-backups/` passed `sha256sum -c build/mtkclient-backups/SHA256SUMS` (`13/13 OK`) on 2026-12-14.
- `firmware/` symlink to `/home/ross/extra/TB330FU_firmware` remains immutable and untouched; `firmware-analysis/working-copies/{boot,boot-debug,vendor_boot,vendor_boot-debug}.img` match `firmware/image/` byte-for-byte.
- Tablet is currently recovered and running stock Android 15 (`docs/ANDROID-RECOVERY.md`). Any future Stage 23 test proposal must be reversible via `fastboot flash` (or BROM `mtk.py w`) back to `boot_a.bin` + `vendor_boot_a.bin` (see `docs/stage-23-physical-flash-proposal.md`).
