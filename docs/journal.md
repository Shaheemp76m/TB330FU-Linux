---
page-id: 44
---
# Engineering Journal — TB330FU-Linux

Chronological log of all reconnaissance, research, build, testing, failures, and Git milestones.

---

## 2026-12-10

### `14:42 +05:30` — Phase 0 Host & Phase 1 Upstream Reconnaissance
- **Host inspected:** Arch Linux (`x86_64`), kernel `7.3.7-zen1-1-zen`, `Intel(R) Celeron(R) CPU N3060 @ 1.60GHz` (2 cores), `3.7 GiB` RAM, `1.9 GiB` swap, `42 GiB` free on `/dev/sda6`.
- **Host tools verified:** `git`, `adb`, `fastboot`, `gcc`, `dtc`, `qemu-aarch64` (`11.1.4`), `qemu-system-aarch64`, `mkbootimg`, `python3`, `make`, `cmake`, `ninja`, `meson`, `curl`, `wget`, `gh`.
- **Upstream repositories cloned (into scratch workspace) and inspected:**
  - `https://github.com/feliksyasnopolski/nevedoma-zverushka` (`GPL-3.0-or-later`, last push `2026-09-08`)
  - `https://github.com/Barley-Project/tb330fu-ubuntu` (`GPL-3.0-or-later`, last push `2026-10-15`)
- **Documentation created:**
  - `docs/development-host.md`, `docs/hardware-inventory.md`, `docs/firmware-inventory.md`, `docs/boot-chain-research.md`, `docs/research-comparison.md`, `docs/hardware-compatibility.md`, `docs/recovery-plan.md`.

### `14:51–14:54 +05:30` — Phase 0 On-Device ADB Reconnaissance (Tailscale Wireless Debugging)
- **Connection:** Paired and connected to `100.100.198.47:37781` (`shaheems-lenovo-tab-m11-1`) via `adb pair` / `adb connect`.
- **Verified device properties:**
  - Model / Board / SoC: `LENOVO` `TB330FU` (`barley_row_wifi`), `ro.board.platform=mt6768`, `ro.hardware=mt8786`, `aarch64`.
  - Firmware: `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15, security patch `2026-10-05`, fingerprint `Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys`).
  - Kernel: `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` (`#1 SMP PREEMPT Sat Jan 3 21:50:53 UTC 2026`).
  - Lock / AVB state: `ro.boot.slot_suffix=_a`, `ro.boot.verifiedbootstate=green`, `ro.boot.flash.locked=1`, `ro.boot.vbmeta.device_state=locked`, `sys.oem_unlock_allowed=0`.
  - Memory & storage: `MemTotal=3905668 kB`, `SwapTotal=2929244 kB`, `/data` `45G` total / `25G` available (`44%` used).
  - Full `/dev/block/by-name/` A/B partition layout documented in `docs/partition-map.md`.
- **Kernel config pulled:** `/proc/config.gz` saved to `kernel/stock.config` (`CONFIG_LOCALVERSION="-4k"`, `CONFIG_CFI_CLANG=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SIG=y`, `CONFIG_DEBUG_INFO_BTF=y`, `CONFIG_DEBUG_INFO_BTF_MODULES=y`, `CONFIG_ZRAM=m`).
- **Host Phase 2 setup:** Created `.gitignore`, `scripts/check-host.sh`, `docs/build-environment.md`, and `README.md`. Verified `pahole` (`1:1.32-1`), `cpio` (`2.15-3`), `lz4` (`1:1.11.1-1`), `zstd` (`1.6.0-1`) installed; `aarch64-linux-gnu-gcc` and `bpf` (`bpftool`) missing.
- **Git Commit (`14:55:53 +0530`):** `5de6b67` — `docs: complete Phase 0/1 reconnaissance and initialize Phase 2 host setup`.

### `14:57–15:04 +05:30` — Phase 3 Toolchain & Kernel Source Acquisition
- **Verified exact AOSP kernel commit:** `f9c84f40b6ba6152b6f51daba0193c9564af4172` (`ANDROID: Initialize android15-6.6-2026-01`), matching `6.6.118-android15-8-gf9c84f40b6ba`.
- **Scripts created & executed:**
  - `scripts/fetch-kernel.sh`: Shallow-fetched `https://android.googlesource.com/kernel/common` at `f9c84f40b6ba6152b6f51daba0193c9564af4172` into `upstream/kernel-common/` (`0` exit, completed `15:00 +05:30`).
  - `scripts/fetch-clang.sh`: Downloaded and extracted Android Clang `r510928` (`clang version 18.0.0`, build `11368308`) into `toolchains/clang-r510928/` (`0` exit, completed `15:04 +05:30`).
- **Patch & prepare script created:**
  - `kernel/patches/libbpf-const-correctness.patch` (fixes `char *next_path` -> `const char *next_path` in `tools/lib/bpf/libbpf.c` for `-Werror` on modern glibc).
  - `scripts/prepare-kernel.sh` (prepares `build/kernel-6.6.118/` with `kernel/stock.config` and Android Clang `r510928`).

### `15:05–15:08 +05:30` — Governance & Kernel Prepare Test
- **Git Commit (`15:06:24 +0530`):** `99e771e` — `docs(governance): add AI_RULES.md engineering constitution`.
- **Git Commit (`15:06:32 +0530`):** `1f0e865` — `build(kernel): add clang/kernel fetch and prepare scripts for 6.6.118` (with `.gitattributes` `*.patch -whitespace`).
- **Test (`scripts/prepare-kernel.sh`):** `FAILED` (exit code `2`) at `include/generated/timeconst.h` due to missing `bc` (`/bin/sh: line 1: bc: command not found`). Earlier stages (`libbpf` patch, `olddefconfig`, host tools, `scripts/mod/empty.o`, `devicetable-offsets.s`) succeeded.
- **Fix:** Added `bc` requirement to `scripts/check-host.sh` and `docs/build-environment.md`.
- **Git Commit (`15:08:05 +0530`):** `fbd6197` — `fix(build): require bc in check-host.sh and build-environment.md`.

### `15:16–15:24 +05:30` — Engineering Journal & GitHub Remote Setup
- **Git Commit (`15:16:14 +0530`):** `d4d75c8` — `docs(journal): initialize engineering journal with Phase 0-3 log`.
- **GitHub Repository (`Shaheemp76m/TB330FU-Linux`):** Created public repo via `gh repo create`, set description and 12 topics, and pushed `master` (`15:24:36 +0530`).

### `15:25–15:30 +05:30` — Phase 2/3 Host Verification & `6.6.118` Kernel Tree Preparation
- **Host packages installed:** `aarch64-linux-gnu-gcc`, `bc`, `bpf` (`bpftool`). `./scripts/check-host.sh` exited `0` with all required and cross-build tools verified.
- **`scripts/prepare-kernel.sh` (Run 1):** Failed `kernelrelease` guard (`...-4k+` instead of `...-4k`) because `scripts/setlocalversion` appends `+` when `LOCALVERSION` is unset on a dirty/untagged git tree.
- **Fix & Re-test:** Added `export LOCALVERSION=""` to `scripts/prepare-kernel.sh`. Re-run exited `0`, confirming `Prepared kernelrelease: 6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` and `modules_prepare` succeeded at `build/kernel-6.6.118/`.
- **Git Commit (`15:30:11 +0530`):** `c9fbea4` — `fix(kernel): set LOCALVERSION="" in prepare-kernel.sh and verify 6.6.118 prep`.

### `15:37–15:39 +05:30` — Official Recovery & OEM Unlocking Research
1. **Date & time:** `2026-12-10 15:37–15:39 +05:30`
2. **Phase & stage:** Phase 0/4 Recovery-First Research
3. **Objective:** Research and document the official Lenovo recovery and OEM-unlocking status for `TB330FU` (`ZUI 17.0.502` / Android 15) without touching the tablet.
4. **Exact actions performed:** Inspected Git status (`master` @ `c9fbea4`), performed web searches for official Lenovo Software Fix recovery and `TB330FU` OEM unlocking / bootloader behavior, and updated `docs/recovery-plan.md` and `README.md`.
5. **Files created, modified or removed:** Modified `docs/recovery-plan.md`, `README.md`, `docs/journal.md`.
6. **Commands executed:** `git status -s`, `git branch --show-current`, `git log -2 --oneline`.
7. **Results & observed output:**
   - Official recovery tool identified as **Lenovo Software Fix** (formerly Rescue and Smart Assistant / LMSA, Windows 10/11).
   - Community/Lenovo forum reports indicate `TB330FU` ZUI builds often fail `fastboot flashing unlock` with `unlock_ability = 0` or `Sn Image Auth fail` (requiring a Lenovo-signed `sn.img` token).
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** Cross-checked against on-device ADB findings (`ro.boot.flash.locked=1`, `sys.oem_unlock_allowed=0`). Physical recovery/unlock remains `NOT TESTED`.
11. **Current project state:** Host `6.6.118` `modules_prepare` verified; physical-device boot experiments remain `BLOCKED` pending exact stock firmware and official unlock feasibility check.
12. **Remaining risks or unknowns:** Whether the **OEM Unlocking** toggle in Developer options is enabled/available on this unit's `ZUI 17.0.502` build, and availability of the exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` stock images.
13. **Next planned action:** Have the user inspect (without toggling) whether **OEM Unlocking** is available in Developer options, and/or acquire the exact stock firmware package via Lenovo Software Fix.

### `15:41 +05:30` — OEM Unlocking Availability Confirmed (Left Disabled)
1. **Date & time:** `2026-12-10 15:41 +05:30`
2. **Phase & stage:** Phase 0/4 Recovery-First Check
3. **Objective:** Record user verification of the **OEM Unlocking** toggle state in Developer options and document official firmware acquisition paths.
4. **Exact actions performed:** Updated `docs/recovery-plan.md` and `docs/journal.md`; committed and pushed `master` to `origin/master` (per explicit user approval).
5. **Files created, modified or removed:** Modified `docs/recovery-plan.md`, `docs/journal.md`.
6. **Commands executed:** `git add`, `git diff --cached --check`, `git commit`, `git push origin master`.
7. **Results & observed output:** User confirmed **OEM Unlocking** in Developer options is not greyed out and can be turned on (left OFF).
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `git diff --cached --check` and `git status` clean; `fastboot` unlock itself remains `NOT TESTED`.
11. **Current project state:** Physical-device boot experiments remain `BLOCKED` until exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` stock firmware images are downloaded and verified.
12. **Remaining risks or unknowns:** Exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware package not yet acquired; `fastboot flashing unlock` behavior on `ZUI 17.0.502` (`sn.img` vs standard unlock) is `NOT TESTED`.
13. **Next planned action:** Download the exact stock firmware package via **Lenovo Software Fix** (or verify on `mirrors.lolinet.com/firmware/lenovo/tb330fu/` if present) and extract/SHA-256 verify `boot.img`, `vendor_boot.img`, `dtbo.img`, and `vbmeta.img` on the Arch host.

### `15:43–15:45 +05:30` — Linux Firmware Acquisition Options Checked (`lolinet` & `LMFD`)
1. **Date & time:** `2026-12-10 15:43–15:45 +05:30`
2. **Phase & stage:** Phase 0/4 Recovery-First Research (Linux Host Tooling)
3. **Objective:** Check whether the exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware can be downloaded natively on Arch Linux.
4. **Exact actions performed:**
   - Queried `https://mirrors.lolinet.com/firmware/lenowow/2023/Tab_M11_2024/TB330FU/` via `curl`.
   - Cloned and inspected `https://github.com/enigma550/LenovoMotoFirmwareDownloader` (`GPL-3.0`) in the scratch workspace and queried its latest GitHub release assets.
5. **Files created, modified or removed:** Modified `docs/journal.md` only (external repo inspected in scratch workspace).
6. **Commands executed:** `curl -sL ...`, `git clone --depth 1 ...`, `which bun node`, `curl -s https://api.github.com/repos/enigma550/LenovoMotoFirmwareDownloader/releases/latest`.
7. **Results & observed output:**
   - `lolinet` hosts `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.074_ST_250417.zip` and `17.0.138_ST_250614.zip` (`~6.3 GB`), but does **not** host `17.0.502_ST_261010`.
   - `LenovoMotoFirmwareDownloader` is a GUI app (Electrobun + Angular) requiring interactive browser sign-in with a Lenovo account (`core/features/auth/login.ts`); prebuilt Linux x64 AppImage (`canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage`) is available on GitHub Releases. MediaTek rescue mode is not supported in LMFD.
8. **Errors encountered:** `bun` not installed on host (not required if using the prebuilt AppImage).
9. **Error resolution:** Identified prebuilt Linux x64 AppImage release asset as the no-build path.
10. **Verification performed:** `VERIFIED` `lolinet` directory listing and `LMFD` release asset URLs via `curl`; `LMFD` firmware download itself is `NOT TESTED` (requires interactive Lenovo login).
11. **Current project state:** Physical-device boot experiments remain `BLOCKED` pending `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware download.
12. **Remaining risks or unknowns:** Whether Lenovo's LMSA API via `LMFD` currently serves `17.0.502_ST_261010` for this device's serial number (`NOT TESTED`).
13. **Next planned action:** Download and run `canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` (download-only, no Rescue/Flash) to fetch `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` into `firmware/`.

### `15:49 +05:30` — Firmware Acquisition Method Selected (Official Windows Software Fix)
1. **Date & time:** `2026-12-10 15:49 +05:30`
2. **Phase & stage:** Phase 0/4 Recovery-First Preparation
3. **Objective:** Record user decision to use official **Lenovo Software Fix** on Windows to obtain the stock `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware package.
4. **Exact actions performed:** Updated `docs/journal.md` and committed locally.
5. **Files created, modified or removed:** Modified `docs/journal.md`.
6. **Commands executed:** `git add`, `git diff --cached --check`, `git commit`, `git status`.
7. **Results & observed output:** User chose the official Windows **Lenovo Software Fix** path over `LMFD`.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `git diff --cached --check` and `git status` clean. Firmware download itself is `NOT TESTED` / pending user execution on Windows.
11. **Current project state:** Physical-device boot experiments remain `BLOCKED` pending `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware acquisition and SHA-256 verification.
12. **Remaining risks or unknowns:** Exact build match (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`) and checksums must be verified once copied to `firmware/`.
13. **Next planned action:** User downloads the ROM via Lenovo Software Fix on Windows (without flashing/rescuing the tablet) and copies it into `/home/ross/projects/TB330FU-Linux/firmware/`.

### `16:24 +05:30` — LMFD Step 1: Upstream Repository & Release Inspection
1. **Date & time:** `2026-12-10 16:24 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition — Step 1 (Inspect Before Downloading)
3. **Objective:** Inspect `enigma550/LenovoMotoFirmwareDownloader` repository status, license, releases, and Linux x64 AppImage metadata before downloading.
4. **Exact actions performed:** Queried GitHub REST API for repository metadata and the latest 10 releases/assets.
5. **Files created, modified or removed:** Modified `docs/journal.md`.
6. **Commands executed:** `curl -s https://api.github.com/repos/enigma550/LenovoMotoFirmwareDownloader`, `curl -s "https://api.github.com/repos/enigma550/LenovoMotoFirmwareDownloader/releases?per_page=10"`.
7. **Results & observed output:**
   - Repository `enigma550/LenovoMotoFirmwareDownloader` is **archived** (`archived: True`, `disabled: False`, `license: GPL-3.0`, `pushed_at: 2026-05-04T16:43:02Z`).
   - Latest release tag: `v0.0.4-canary.d78ca65` (published `2026-05-03T14:32:16Z`; rolling `canary` tag points to the same build; no `stable` release exists).
   - Linux x64 AppImage asset: `canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` (`259190687` bytes).
   - Published GitHub asset digest: `sha256:f41483daee0652fc2170b9839b68c43f427c3c2f3e3e87c53196b38435e60bb1`.
   - Download URL: `https://github.com/enigma550/LenovoMotoFirmwareDownloader/releases/download/v0.0.4-canary.d78ca65/canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage`.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` repository archived status, release tag, asset name, size, URL, and SHA-256 digest via GitHub API.
11. **Current project state:** Step 1 complete; no binary downloaded or executed yet.
12. **Remaining risks or unknowns:** Upstream repository is archived (unmaintained since `2026-05-04`), so Lenovo LMSA API compatibility with current endpoints is `NOT TESTED`.
13. **Next planned action:** Await user confirmation to proceed to Step 2 (download `canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` into `tools/firmware-downloader/` and verify SHA-256) and Step 3 (inspect before execution).

### `16:26 +05:30` — LMFD Step 2 & Step 3: Download, SHA-256 Verification, and Pre-Execution Inspection
1. **Date & time:** `2026-12-10 16:26 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition — Step 2 (Download) & Step 3 (Inspect Before Execution)
3. **Objective:** Download the official Linux x64 LMFD AppImage, verify its SHA-256 digest, and inspect its metadata and functionality before requesting approval to launch.
4. **Exact actions performed:**
   - Added `*.AppImage` to `.gitignore` so the 247 MiB binary is not committed.
   - Downloaded `canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` from GitHub Releases into `tools/firmware-downloader/`.
   - Verified `sha256sum` against the publisher's GitHub API digest and inspected `file`, `stat`, `electrobun.config.ts`, and `package.json`.
5. **Files created, modified or removed:**
   - Created (gitignored): `tools/firmware-downloader/canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` (`259190687` bytes, mode `644`).
   - Modified: `.gitignore`, `docs/journal.md`.
6. **Commands executed:** `curl --fail --location ...`, `ls -lh`, `stat -c "size=%s mode=%a"`, `file`, `sha256sum`.
7. **Results & observed output:**
   - Download URL: `https://github.com/enigma550/LenovoMotoFirmwareDownloader/releases/download/v0.0.4-canary.d78ca65/canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage`
   - Release tag: `v0.0.4-canary.d78ca65`
   - SHA-256 (`VERIFIED` match): `f41483daee0652fc2170b9839b68c43f427c3c2f3e3e87c53196b38435e60bb1`
   - File type: `ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), static-pie linked, BuildID[sha1]=d478815b163280f5888af2c9246793c6b4d499c5, stripped` (DwarFS AppImage, `com.github.enigma550.lenovomotofirmwaredownloader` v`0.0.4`).
   - Functionality separation: Firmware lookup/download (`core/features/auth/`, `catalog/`, `firmware/`, `downloads/`) is separate from Rescue Lite / ADB / Fastboot (`fastboot-bun-ts`, `@yume-chan/adb`, `usb`, `spd-tool-bun`, `qdl`).
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `SHA256_MATCH: VERIFIED`; binary not yet executed (`NOT TESTED`).
11. **Current project state:** Step 2 & Step 3 complete; awaiting explicit user approval for Step 4 (making AppImage executable and launching it for Lenovo account sign-in and `TB330FU` firmware lookup/download only).
12. **Remaining risks or unknowns:** Archived upstream (`2026-05-04`) may or may not work with current Lenovo LMSA auth/API endpoints (`NOT TESTED`); whether `17.0.502_ST_261010` is listed is `UNKNOWN`.
13. **Next planned action:** Request user approval to `chmod +x` and launch `tools/firmware-downloader/canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` for Step 4 (Lenovo sign-in + `TB330FU` firmware lookup/download only, tablet disconnected).

### `16:28–16:29 +05:30` — LMFD Step 4 Execution Failed (`SIGILL` on Celeron N3060)
1. **Date & time:** `2026-12-10 16:28–16:29 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition — Step 4 (Launch LMFD)
3. **Objective:** Launch the verified LMFD AppImage for Lenovo account sign-in and `TB330FU` firmware download only.
4. **Exact actions performed:** Marked `canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage` executable (`chmod +x`), launched it with `WAYLAND_DISPLAY=wayland-1` / `DISPLAY=:0`, and declined the optional udev-rules prompt (`No`, then `Yes` to suppress future prompts).
5. **Files created, modified or removed:** Changed permissions (`+x`) on `tools/firmware-downloader/canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage`; modified `docs/journal.md`.
6. **Commands executed:** `chmod +x ...`, `./canary-anylinux-x64-v0.0.4-d78ca65-LMFD.AppImage`.
7. **Results & observed output:**
   - `Launcher starting on linux...`
   - `Spawning: .../bin/bun .../Resources/main.js`
   - `Child process spawned with PID 1895`
   - `Child process terminated by signal: 4` (exit code `132`, `SIGILL`).
8. **Errors encountered:** `SIGILL` (Illegal Instruction, signal 4, exit code 132) in the bundled `bun` runtime.
9. **Error resolution:** Root cause identified: the host CPU (`Intel Celeron N3060`, Braswell) lacks AVX/AVX2 instructions required by standard x64 `bun` builds (`bun-linux-x64-baseline` is required on non-AVX2 CPUs). Not yet resolved on-host.
10. **Verification performed:** Observed exact exit code `132` / `signal: 4` in task output.
11. **Current project state:** Prebuilt LMFD x64 AppImage is `UNSUPPORTED` on this non-AVX2 host CPU; firmware acquisition remains `BLOCKED`.
12. **Remaining risks or unknowns:** Running LMFD from source with `bun-linux-x64-baseline` on Arch Linux is `NOT TESTED` (and `electrobun` / `libcef.so` may also have CPU/SSE/AVX assumptions).
13. **Next planned action:** Decide between (a) testing `bun-linux-x64-baseline` + `LMFD` source on Arch Linux, or (b) using official **Lenovo Software Fix** on a Windows machine to download `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`.

### `16:31–16:36 +05:30` — LMFD Source Build Attempt with `bun-linux-x64-baseline`
1. **Date & time:** `2026-12-10 16:31–16:36 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition — Host Tooling Workaround Test
3. **Objective:** Test running `LenovoMotoFirmwareDownloader` from source using `bun-linux-x64-baseline` (`1.4.5`) and `LE_MOTO_RENDERER_LINUX=native` on the non-AVX2 Celeron N3060 host.
4. **Exact actions performed:** Downloaded `bun-linux-x64-baseline` (`1.4.5`) into scratch workspace, ran `bun install` in `LMFD` and `web/`, and ran `LE_MOTO_RENDERER_LINUX=native bun run start:native`.
5. **Files created, modified or removed:** Modified `docs/journal.md` only (all `bun` / `LMFD` build files kept in scratch workspace).
6. **Commands executed:** `bun --version`, `bun install`, `LE_MOTO_RENDERER_LINUX=native bun run start:native`.
7. **Results & observed output:**
   - `bun-linux-x64-baseline` (`1.4.5`) ran without `SIGILL` and `ng build` succeeded (`65.176s`).
   - `launch-dev.ts` failed at `[6/7] Building desktop wrapper...`: `error: Could not locate a packaged dev app. Expected an Electrobun build output with version.json.` (exit code `1`).
8. **Errors encountered:** `launch-dev.ts` exit code `1` at Electrobun dev-app packaging.
9. **Error resolution:** Not pursued further; archived `LMFD` desktop wrapper is not viable without additional debugging on this host.
10. **Verification performed:** Observed exact `launch-dev.ts` error output.
11. **Current project state:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` firmware acquisition remains `BLOCKED` on this Arch host.
12. **Remaining risks or unknowns:** None beyond pending firmware acquisition.
13. **Next planned action:** Use official **Lenovo Software Fix** on a Windows machine (download-only, no Rescue/Flash) to obtain `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` and copy it to `firmware/`.

### `16:38 +05:30` — Upstream Firmware Sourcing Check & Windows Login Block
1. **Date & time:** `2026-12-10 16:38 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition
3. **Objective:** Check how `tb330fu-ubuntu` and `nevedoma-zverushka` sourced their stock firmware after user reported Windows Lenovo Software Fix login failure.
4. **Exact actions performed:** Grepped `tb330fu-ubuntu/docs/` and `nevedoma-zverushka/docs/` for firmware sourcing details; updated `docs/journal.md`.
5. **Files created, modified or removed:** Modified `docs/journal.md`.
6. **Commands executed:** `grep -rn -iE "lolinet|software fix|lmsa|row074|..."`.
7. **Results & observed output:**
   - Both upstream repos require the user to supply their own stock firmware (`tb330fu-ubuntu` uses `ROW074`, which is mirrored on `lolinet` as `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.074_ST_250417.zip` without login).
   - `17.0.502_ST_261010` (Oct 2026) is newer than `lolinet` mirrors (`17.0.074`, `17.0.138`).
   - Windows Lenovo Software Fix login is currently failing for the user (`BLOCKED`).
8. **Errors encountered:** Windows Software Fix login failure (reported by user).
9. **Error resolution:** Unresolved; do **not** substitute `17.0.074` or `17.0.138` for `17.0.502_ST_261010` on the physical tablet.
10. **Verification performed:** `VERIFIED` upstream repo documentation; physical-device recovery remains `BLOCKED`.
11. **Current project state:** Host-only Phase 3 (`build/kernel-6.6.118/`) is prepared; physical-device boot experiments remain `BLOCKED`.
12. **Remaining risks or unknowns:** Obtaining `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` stock images without Software Fix login.
13. **Next planned action:** Continue safe host-only Phase 3/5 work (e.g., kernel/module research or rootfs tooling) while `17.0.502_ST_261010` firmware acquisition is resolved.

### `16:40 +05:30` — ADR-0001: ARM64 Rootfs & Wayland Desktop Stack
1. **Date & time:** `2026-12-10 16:40 +05:30`
2. **Phase & stage:** Phase 5/7 Architecture Design (Host-Only)
3. **Objective:** Document the proposed ARM64 rootfs distribution and Wayland desktop stack options, trade-offs, and recommendation in `docs/decisions/0001-rootfs-and-desktop-stack.md`.
4. **Exact actions performed:** Created `docs/decisions/0001-rootfs-and-desktop-stack.md` (`PROPOSED`) and updated `docs/journal.md`.
5. **Files created, modified or removed:** Created `docs/decisions/0001-rootfs-and-desktop-stack.md`; modified `docs/journal.md`.
6. **Commands executed:** `git add`, `git diff --cached --check`, `git commit`, `git status`.
7. **Results & observed output:** ADR-0001 recorded with status `PROPOSED`.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `git diff --cached --check` and `git status` clean.
11. **Current project state:** Host-only `6.6.118` `modules_prepare` verified; ADR-0001 proposed; physical-device boot experiments remain `BLOCKED` pending `17.0.502_ST_261010` firmware.
12. **Remaining risks or unknowns:** Hardware bring-up and Mesa/Panfrost behavior on `6.6.118` are `NOT TESTED`.
13. **Next planned action:** Continue host-only Phase 3/5 work (e.g., inspect `tb330fu-ubuntu`/`nevedoma-zverushka` `stage1` & `tb330fu-devd` design) or acquire `17.0.502_ST_261010` firmware.

### `16:44 +05:30` — Phase 4 `stage1` / `devd` Inspection & ADR-0002
1. **Date & time:** `2026-12-10 16:44 +05:30`
2. **Phase & stage:** Phase 4 Boot Process Design (Host-Only)
3. **Objective:** Inspect upstream `init.c`, `stage1.sh`, and `tb330fu-devd` implementations and document our `vendor_boot` v4 / `stage1` / `devd` design in ADR-0002.
4. **Exact actions performed:** Read `nevedoma-zverushka` (`src/boot/init.c`, `src/boot/stage1.sh`, `docs/DEVD.md`) and `tb330fu-ubuntu` (`vendor-boot/stage1.sh`); verified `CONFIG_DEVTMPFS` is absent in `kernel/stock.config`; created `docs/decisions/0002-vendor-boot-stage1-and-devd.md` (`PROPOSED`); updated `docs/journal.md`.
5. **Files created, modified or removed:** Created `docs/decisions/0002-vendor-boot-stage1-and-devd.md`; modified `docs/journal.md`.
6. **Commands executed:** `git add`, `git diff --cached --check`, `git commit`, `git status`.
7. **Results & observed output:** Confirmed stock GKI kernel lacks `devtmpfs`, requiring `tmpfs` `/dev` + static early nodes in `stage1` + `tb330fu-devd` in userspace, and documented the `/dev/null` `mknod`-first ordering requirement.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` upstream source inspection and `kernel/stock.config` check; `vendor_boot` build/boot remains `NOT TESTED` / `BLOCKED`.
11. **Current project state:** Host-only Phase 4 boot architecture documented (`ADR-0002`); physical-device boot experiments remain `BLOCKED` pending `17.0.502_ST_261010` stock firmware.
12. **Remaining risks or unknowns:** Exact early module list (`modules.load`) for `6.6.118-android15-8` cannot be finalized until stock `vendor_boot.img` / `/vendor/lib/modules` from `17.0.502_ST_261010` is extracted.
13. **Next planned action:** Extract/check the running tablet's non-destructive `/vendor/lib/modules/` list and `modules.load` (if readable via `adb shell`) or wait for `17.0.502_ST_261010` firmware acquisition.

### `16:47 +05:30` — `boot/init.c` Static AArch64 Wrapper & QEMU Smoke Test
1. **Date & time:** `2026-12-10 16:47 +05:30`
2. **Phase & stage:** Phase 4 Boot Tooling (Host-Only)
3. **Objective:** Check ADB connectivity for `/vendor/lib/modules/modules.load`, and implement + test a minimal static AArch64 PID 1 `init` wrapper (`boot/init.c` + `boot/Makefile`).
4. **Exact actions performed:**
   - Checked `adb -s 100.100.198.47:37781` (not currently attached).
   - Created `boot/init.c` (`GPL-3.0-or-later`) and `boot/Makefile`.
   - Cross-compiled `build/boot/init` with `aarch64-linux-gnu-gcc` and tested under `qemu-aarch64`.
5. **Files created, modified or removed:**
   - Created: `boot/init.c`, `boot/Makefile`.
   - Built (gitignored): `build/boot/init` (`796K` static ARM64 ELF).
   - Modified: `docs/journal.md`.
6. **Commands executed:** `adb devices -l`, `make -C boot clean all`, `file build/boot/init`, `qemu-aarch64 build/boot/init`.
7. **Results & observed output:**
   - `adb`: `device '100.100.198.47:37781' not found`.
   - `make` (Run 1): failed (`'O_CLOEXEC' undeclared` under `-std=c11`).
   - `make` (Run 2): succeeded (`ELF 64-bit LSB executable, ARM aarch64, statically linked`).
   - `qemu-aarch64`: printed `TB330FU INIT: exec BusyBox stage1`, `TB330FU INIT: execve failed, errno=2`, exited `127` (`ENOENT` expected on host).
8. **Errors encountered:** `O_CLOEXEC` undeclared under strict `-std=c11`.
9. **Error resolution:** Added `-D_POSIX_C_SOURCE=200809L` to `CFLAGS` in `boot/Makefile`.
10. **Verification performed:** `VERIFIED` static AArch64 compilation and `qemu-aarch64` user-mode execution; physical-device boot remains `NOT TESTED` / `BLOCKED`.
11. **Current project state:** `boot/init` cross-compiles and passes `qemu-aarch64` smoke test; physical-device work remains `BLOCKED` pending `17.0.502_ST_261010` firmware.
12. **Remaining risks or unknowns:** `stage1.sh`, static AArch64 `busybox`, and `6.6.118` `modules.load` closure are not yet implemented.
13. **Next planned action:** Implement `boot/stage1.sh` (with `/dev/null`-first safety and controller-based root discovery) or reconnect ADB wireless debugging to inspect `/vendor/lib/modules/modules.*`.

### `16:49 +05:30` — `boot/stage1.sh` Early-Boot Script Implemented
1. **Date & time:** `2026-12-10 16:49 +05:30`
2. **Phase & stage:** Phase 4 Boot Tooling (Host-Only)
3. **Objective:** Implement the POSIX `sh` early-boot script (`boot/stage1.sh`) for the `vendor_boot` ramdisk.
4. **Exact actions performed:** Wrote `boot/stage1.sh` (`GPL-3.0-or-later`), marked it executable, validated syntax with `sh -n`, and updated `docs/journal.md`.
5. **Files created, modified or removed:** Created `boot/stage1.sh`; modified `docs/journal.md`.
6. **Commands executed:** `chmod +x boot/stage1.sh`, `sh -n boot/stage1.sh`, `git add`, `git diff --cached --check`, `git commit`.
7. **Results & observed output:** `sh -n boot/stage1.sh` exited `0` (`SH_SYNTAX_OK`). `shellcheck` not installed on host.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` POSIX shell syntax (`sh -n`). Runtime execution in `vendor_boot` / QEMU system boot is `NOT TESTED` / `BLOCKED`.
11. **Current project state:** Both `boot/init.c` and `boot/stage1.sh` are in place; physical-device work remains `BLOCKED` pending `17.0.502_ST_261010` stock firmware.
12. **Remaining risks or unknowns:** Static AArch64 `busybox`, `6.6.118` `modules.load` closure, and `vendor_boot` v4 repacking script are not yet built.
13. **Next planned action:** Create a host-only `vendor_boot` ramdisk CPIO packager/validator test script, or fetch/verify static AArch64 `busybox` when ready.

### `16:51 +05:30` — Alternative Firmware Acquisition Investigation (`17.0.502_ST_261010`)
1. **Date & time:** `2026-12-10 16:51 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition Investigation
3. **Objective:** Investigate alternative acquisition routes for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` (`5.85 GB`, gated on HalabTech) across public archives, Lenovo OTA/support channels, and community repositories.
4. **Exact actions performed:** Searched web for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`, `S2003138_261010_ROW`, and `17.0.502` OTA/firmware sources; cross-checked `lolinet` and upstream repos; updated `docs/firmware-inventory.md`, `README.md`, and `docs/journal.md`.
5. **Files created, modified or removed:** Modified `docs/firmware-inventory.md`, `README.md`, `docs/journal.md`.
6. **Commands executed:** `search_web` queries; `git add`, `git diff --cached --check`, `git commit`, `git status`.
7. **Results & observed output:**
   - No free public direct download mirror for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` was found.
   - `HalabTech` lists `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` (`5.85 GB`, consistent with a full factory package rather than an incremental OTA), third-party, no public checksum, `BLOCKED` by membership limits.
   - `lolinet` hosts only older full factory packages (`17.0.074` and `17.0.138`), which are incompatible with `17.0.502`.
   - Official Lenovo channel remains **Lenovo Software Fix** (or tablet OTA settings for in-place updates only, which does not provide extractable partition images).
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` candidate status and gaps in `docs/firmware-inventory.md`; `git diff --cached --check` passed.
11. **Current project state:** Host-only Phase 3 (`modules_prepare`) and Phase 4 (`boot/init.c`, `boot/stage1.sh`) tooling progressing; physical-device work remains `BLOCKED` pending `17.0.502_ST_261010` firmware.
12. **Remaining risks or unknowns:** Exact partition contents and checksums of `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` remain `UNKNOWN` until obtained via an official channel.
13. **Next planned action:** Continue host-only Phase 3/4 tooling (e.g., `vendor_boot` ramdisk CPIO packager/validator) while investigating why Windows Software Fix login failed (e.g., Lenovo ID / network / browser OAuth).

### `16:54 +05:30` — Exhaustive Public Archive Search (`archive.org`, XDA, Web)
1. **Date & time:** `2026-12-10 16:54 +05:30`
2. **Phase & stage:** Phase 0/4 Firmware Acquisition
3. **Objective:** Search Internet Archive (`archive.org`), XDA Forums, and public web indexes for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` (`2026-10-28` release).
4. **Exact actions performed:** Queried Internet Archive `advancedsearch.php?q=TB330FU` API and ran web searches excluding HalabTech; updated `docs/firmware-inventory.md` and `docs/journal.md`.
5. **Files created, modified or removed:** Modified `docs/firmware-inventory.md`, `docs/journal.md`.
6. **Commands executed:** `curl -s "https://archive.org/advancedsearch.php?q=TB330FU&..."`, `search_web`, `git add`, `git diff --cached --check`, `git commit`.
7. **Results & observed output:**
   - Internet Archive (`archive.org`): `numFound: 0`, `docs: []`.
   - XDA Forums: references `lolinet` (only up to `17.0.138`) and official Lenovo Software Fix / LMSA.
   - Public web: no free public mirror hosts `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` (HalabTech is the only third-party index found, released Oct 28, 2026, paid-membership gated).
8. **Errors encountered:** None (resource genuinely absent from free public archives).
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` Internet Archive API response (`numFound: 0`); `git diff --cached --check` passed.
11. **Current project state:** Public mirror search exhausted; `17.0.502_ST_261010` firmware acquisition remains `BLOCKED` pending official **Lenovo Software Fix** login on Windows.
12. **Remaining risks or unknowns:** Resolving the Lenovo ID login failure in Windows Software Fix.
13. **Next planned action:** Troubleshoot the Windows Lenovo Software Fix login (e.g., clearing embedded browser cache, using a fresh Lenovo ID, or checking system clock/DNS/firewall) to download `17.0.502_ST_261010`, while continuing host-only Phase 4 tooling in parallel.

### `23:27 +05:30` — Autonomous Mode Audit & Dependency-Aware `ROADMAP.md`
1. **Date & time:** `2026-12-10 23:27 +05:30`
2. **Phase & stage:** Audit & Planning (Host-Only)
3. **Objective:** Reverify all claimed completed artifacts on disk and establish a dependency-aware host-only `ROADMAP.md`.
4. **Exact actions performed:** Audited `git status`, `check-host.sh`, `toolchains/clang-r510928`, `upstream/kernel-common` (`f9c84f40b6ba6152b6f51daba0193c9564af4172`), `build/kernel-6.6.118/include/config/kernel.release`, and `build/boot/init`; created `ROADMAP.md`; updated `docs/journal.md`.
5. **Files created, modified or removed:** Created `ROADMAP.md`; modified `docs/journal.md`.
6. **Commands executed:** `git status -s`, `scripts/check-host.sh`, `ls -ld ...`, `cat .../kernel.release`, `git -C upstream/kernel-common rev-parse HEAD`.
7. **Results & observed output:** All prior Phase 0–4a host artifacts verified present and consistent; `35G` disk free, `2.1Gi` RAM available.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` all paths, `kernel.release` (`6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`), and `git` state.
11. **Current project state:** Ready to execute host-only build pipeline starting with static AArch64 BusyBox + `stage1` CPIO packager/validator.
12. **Remaining risks or unknowns:** Stock `17.0.502_ST_261010` firmware acquisition remains `BLOCKED` separately; physical hardware boot/testing remains `BLOCKED`.
13. **Next planned action:** Build static AArch64 BusyBox from official source and implement `scripts/pack-stage1-ramdisk.sh` + offline validator.

### `23:37 +05:30` — Static AArch64 BusyBox & `stage1` CPIO Packager/Validator
1. **Date & time:** `2026-12-10 23:37 +05:30`
2. **Phase & stage:** Phase 4a Boot Tooling (Host-Only)
3. **Objective:** Build static AArch64 BusyBox (`1_36_stable`) reproducibly from source and implement/validate a deterministic `stage1` `newc` CPIO + LZ4 packager.
4. **Exact actions performed:**
   - Created `scripts/build-busybox.sh` (clones `1_36_stable` @ `1a64f6a20aaf6ea4dbba68bbfa8cc1ab7e5c57c4`, enables `CONFIG_STATIC=y`, disables `CONFIG_TC`, builds with `aarch64-linux-gnu-gcc`, verifies applets via `qemu-aarch64`).
   - Created `scripts/pack-stage1-ramdisk.sh` (stages `init`, `busybox`, `stage1.sh`, builds reproducible `newc` CPIO + `lz4 -l -9`, validates entries).
5. **Files created, modified or removed:**
   - Created: `scripts/build-busybox.sh`, `scripts/pack-stage1-ramdisk.sh`.
   - Built (gitignored): `build/boot/busybox`, `build/boot/stage1.cpio`, `build/boot/stage1.cpio.lz4`.
   - Modified: `docs/journal.md`, `ROADMAP.md`, `README.md`.
6. **Commands executed:** `./scripts/build-busybox.sh`, `./scripts/pack-stage1-ramdisk.sh`, `cpio -it`.
7. **Results & observed output:**
   - `build/boot/busybox`: `ELF 64-bit LSB executable, ARM aarch64, statically linked, stripped` (`0c56946642b1c34022b7bcf5f37513f56f225a93f0fa0624a76b1c87ed464451`), all required applets verified via `qemu-aarch64`.
   - `build/boot/stage1.cpio` (`2.8M`, `85e4c4f3...`) and `stage1.cpio.lz4` (`1.7M`, `8fc385aa...`): `STAGE1_RAMDISK_VALIDATION: VERIFIED`.
8. **Errors encountered:**
   - Run 1 of `build-busybox.sh`: `SIGPIPE` (`141`) under `set -o pipefail` when piping `qemu-aarch64 --list | grep -qx`.
   - Run 1 of `pack-stage1-ramdisk.sh`: `cpio -it` prints `init` without `./`, causing `./init` check to fail.
9. **Error resolution:**
   - Buffered `qemu-aarch64 --list` into `APPLETS` variable before `grep`.
   - Updated required entry checks in `pack-stage1-ramdisk.sh` to `init`, `bin/busybox`, etc.
10. **Verification performed:** `VERIFIED` BusyBox applets under `qemu-aarch64` and CPIO structure/checksums; real `vendor_boot` v4 repacking & boot remain `BLOCKED` pending `17.0.502_ST_261010` stock `vendor_boot.img` and `.ko` modules.
11. **Current project state:** Complete host-side `stage1` ramdisk (`init` + `busybox` + `stage1.sh`) builds and validates reproducibly.
12. **Remaining risks or unknowns:** Stock `6.6.118` `.ko` modules and `vendor_boot` v4 container header/DTB are still needed before hardware flashing.
13. **Next planned action:** Port/adapt `tb330fu-devd` (`src/devd/`), cross-compile for AArch64, and run a `qemu-aarch64` smoke test.

### `23:39 +05:30` — `tb330fu-devd` Userspace `/dev` Daemon Ported & Cross-Compiled
1. **Date & time:** `2026-12-10 23:39 +05:30`
2. **Phase & stage:** Phase 4b Userspace `/dev` Management (Host-Only)
3. **Objective:** Port `tb330fu-devd` (`GPL-3.0-or-later`) from `nevedoma-zverushka`, cross-compile statically for AArch64, and verify under `qemu-aarch64`.
4. **Exact actions performed:** Copied `src/devd/*` and `systemd/tb330fu-devd.service` from `nevedoma-zverushka`, added `src/devd/PROVENANCE.md`, compiled with `aarch64-linux-gnu-gcc -static` into `build/userspace/tb330fu-devd`, and tested with `file` and `qemu-aarch64`.
5. **Files created, modified or removed:**
   - Created: `src/devd/*`, `src/devd/PROVENANCE.md`, `systemd/tb330fu-devd.service`.
   - Built (gitignored): `build/userspace/tb330fu-devd`.
   - Modified: `docs/journal.md`, `ROADMAP.md`.
6. **Commands executed:** `make -C src/devd clean all CC=aarch64-linux-gnu-gcc LDFLAGS=-static`, `file build/userspace/tb330fu-devd`, `qemu-aarch64 build/userspace/tb330fu-devd`.
7. **Results & observed output:**
   - Compiled with zero warnings under `-Wall -Wextra -Wpedantic -Wconversion -Wshadow`.
   - `file`: `ELF 64-bit LSB executable, ARM aarch64, version 1 (GNU/Linux), statically linked`.
   - `qemu-aarch64`: executed and exited cleanly with expected non-root `/dev`/`/sys` permission diagnostic (`Permission denied`).
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` static AArch64 compilation and `qemu-aarch64` execution; live `NETLINK_KOBJECT_UEVENT` & `/dev` creation on `TB330FU` remains `NOT TESTED` / `BLOCKED`.
11. **Current project state:** `boot/` (`init`, `busybox`, `stage1.sh`, `stage1.cpio.lz4`) and `src/devd/tb330fu-devd` both cross-compile and pass `qemu-aarch64` checks.
12. **Remaining risks or unknowns:** `generated_ueventd_policy.c` is from `nevedoma-zverushka`; any `ZUI 17.0.502`-specific ueventd additions remain `UNKNOWN` until `17.0.502` `vendor_boot`/firmware is extracted.
13. **Next planned action:** Investigate and test out-of-tree `panfrost.ko` / `gpu_sched.ko` compilation against `build/kernel-6.6.118/` using Android Clang `r510928`.

### `23:41 +05:30` — Out-of-Tree `panfrost.ko` Compile Test Against `6.6.118`
1. **Date & time:** `2026-12-10 23:41 +05:30`
2. **Phase & stage:** Phase 3/6 Kernel & GPU Module Build (Host-Only)
3. **Objective:** Validate that `Barley-Project/tb330fu-ubuntu`'s `panfrost` + `drm_sched` + `tb330fu_gpu` patches apply cleanly to our `6.6.118` `kernel/common` source and compile with Android Clang `r510928`.
4. **Exact actions performed:** Copied `kernel-modules/panfrost/` + `noexport.h` into `kernel/modules/panfrost/`, added `PROVENANCE.md`, created `scripts/build-panfrost.sh`, and ran the build with `KBUILD_MODPOST_WARN=1` (`-j2`).
5. **Files created, modified or removed:**
   - Created: `kernel/modules/panfrost/*`, `kernel/modules/panfrost/PROVENANCE.md`, `scripts/build-panfrost.sh`.
   - Built (gitignored): `build/modules/panfrost/panfrost.ko` (`2.4M`).
   - Modified: `docs/journal.md`, `ROADMAP.md`, `README.md`.
6. **Commands executed:** `./scripts/build-panfrost.sh`, `file build/modules/panfrost/panfrost.ko`, `sha256sum`.
7. **Results & observed output:**
   - `patch_panfrost.py` matched `6.6.118` sources cleanly (`panfrost sources patched`).
   - All 15 objects compiled and linked into `build/modules/panfrost/panfrost.ko` (`ELF 64-bit LSB relocatable, ARM aarch64`, `2.4M`, SHA-256 `f7c6bd0d4016aac392b7364d576fbd278fe592c311be92451af46fad278c7613`).
   - Expected warnings: `Module.symvers is missing` and `Skipping BTF generation ... due to unavailability of vmlinux`.
8. **Errors encountered:** None.
9. **Error resolution:** N/A.
10. **Verification performed:** `VERIFIED` `6.6.118` source patching & Android Clang `r510928` compilation; symbol CRCs, split-BTF, module loading, and Mali-G52 GPU acceleration remain `NOT TESTED` / `BLOCKED` pending `17.0.502` `boot.img`.
11. **Current project state:** `boot/` (`init`, `busybox`, `stage1.sh`, `stage1.cpio.lz4`), `src/devd/tb330fu-devd`, and `panfrost.ko` (compile-only) all build cleanly on host.
12. **Remaining risks or unknowns:** `Module.symvers` and `vmlinux` BTF from `17.0.502` `boot.img` are required before `panfrost.ko` can be safely loaded on the tablet.
13. **Next planned action:** Design and implement `rootfs/` reproducible ARM64 rootfs builder + `systemd` / `zram` / USB NCM / minimal Wayland configuration.

### `23:43 +05:30` — Phase 5 ARM64 Base Rootfs Builder & Systemd Overlay
1. **Date & time:** `2026-12-10 23:43 +05:30`
2. **Phase & stage:** Phase 5 Root Filesystem (Host-Only)
3. **Objective:** Create a reproducible ARM64 rootfs base builder (`scripts/build-rootfs-base.sh`) using official Ubuntu 24.04.5 (`noble`) `ubuntu-base`, install `tb330fu-devd` + `zram` + USB NCM `systemd` units, and validate via `qemu-aarch64`.
4. **Exact actions performed:**
   - Created `rootfs/packages.txt`, `systemd/tb330fu-zram.service`, `systemd/tb330fu-usb-ncm.service`, `rootfs/overlay/usr/libexec/tb330fu-zram`, `rootfs/overlay/usr/libexec/tb330fu-usb-ncm`, and `scripts/build-rootfs-base.sh`.
   - Downloaded `ubuntu-base-24.04.5-base-arm64.tar.gz`, verified SHA-256 against `cdimage.ubuntu.com` `SHA256SUMS`, staged `build/rootfs/`, and ran `sh -n` + `qemu-aarch64` checks.
5. **Files created, modified or removed:**
   - Created: `rootfs/packages.txt`, `systemd/tb330fu-zram.service`, `systemd/tb330fu-usb-ncm.service`, `rootfs/overlay/usr/libexec/tb330fu-zram`, `rootfs/overlay/usr/libexec/tb330fu-usb-ncm`, `scripts/build-rootfs-base.sh`.
   - Built (gitignored): `build/downloads/ubuntu-base-24.04.5-base-arm64.tar.gz`, `build/rootfs/`.
   - Modified: `docs/journal.md`, `ROADMAP.md`, `README.md`.
6. **Commands executed:** `./scripts/build-rootfs-base.sh`, `sh -n`, `qemu-aarch64 -L build/rootfs ...`.
7. **Results & observed output:**
   - `SHA256_MATCH: VERIFIED (a91d5a93010193712d346d761372b7c9db6dfcf093893161c64ca107f05914f2)`.
   - `build/rootfs/bin/dash`: `ELF 64-bit LSB pie executable, ARM aarch64`.
   - `qemu-aarch64` executed `ls` and `tb330fu-devd` against `build/rootfs/`: `ROOTFS_BASE_VALIDATION: VERIFIED`.
8. **Errors encountered:** Run 1 validation used `uname -m` and host-relative `/etc/systemd/system/` inside `qemu-aarch64 -L`.
9. **Error resolution:** Updated validation to invoke `$ROOTFS_DIR/usr/bin/ls` on `$ROOTFS_DIR/etc/systemd/system/tb330fu-*.service` directly.
10. **Verification performed:** `VERIFIED` tarball SHA-256, `sh -n` on `libexec` scripts, and `qemu-aarch64` user-mode execution. Full `apt` package installation, `systemd` PID 1 boot, and `ext4` image creation remain `NOT TESTED`.
11. **Current project state:** Host-only Phase 2/3/4a/4b/5 base components all build and pass offline/QEMU checks; physical-device boot remains `BLOCKED` pending `17.0.502_ST_261010` firmware.
12. **Remaining risks or unknowns:** Full `apt` rootfs population (`rootfs/packages.txt` including `labwc`, `foot`, `wvkbd`, Mesa/Panfrost) and `qemu-system-aarch64` full-system boot test are not yet implemented.
13. **Next planned action:** Create a `qemu-system-aarch64` test harness (`tests/qemu-boot.sh` or `scripts/test-stage1-qemu.sh`) and/or `desktop/` initial `labwc` + `wvkbd` + `foot` configuration.

### `2026-12-11 15:24 +05:30` — Phase A Audit & Terminal-First Roadmap Alignment
- **Objective:** Audit actual repository state and align `ROADMAP.md` with the Terminal-First OS & Failure-Resilient Boot Architecture (Phases A–L).
- **Files changed:** `ROADMAP.md`, `docs/journal.md`.
- **Commands executed:** `git status -s`, `git log -5 --oneline`, `ls -lh build/boot/ build/userspace/ build/modules/panfrost/panfrost.ko`.
- **Results:** Verified `607f3f4` clean (plus untracked `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip.a33383a6.partial` left untouched); all `build/boot/*`, `build/userspace/tb330fu-devd`, and `panfrost.ko` present.
- **Verification:** `VERIFIED` on-disk artifacts; QEMU system boot & failure injection `NOT TESTED`.
- **Next task:** Implement Phase G diagnostic boot-stage tracking, rootfs validation, and `TB330FU-Linux — RECOVERY MODE` in `boot/stage1.sh`.

### `2026-12-11 15:25 +05:30` — Phase G Diagnostic `stage1` & Recovery Mode
- **Objective:** Add observable boot-stage tracking, rootfs validation, and interactive `TB330FU-Linux — RECOVERY MODE` to `boot/stage1.sh`.
- **Files changed:** `boot/stage1.sh`, `ROADMAP.md`, `docs/journal.md`.
- **Commands executed:** `sh -n boot/stage1.sh`, `./scripts/pack-stage1-ramdisk.sh`.
- **Results:** `stage1.cpio` (`5c59cc98...`, `2.8M`) and `stage1.cpio.lz4` (`9de80dab...`, `1.7M`) built and validated (`STAGE1_RAMDISK_VALIDATION: VERIFIED`).
- **Verification:** `sh -n` and CPIO packager `VERIFIED`; live QEMU boot & failure-injection tests `NOT TESTED` (next).
- **Next task:** Build minimal QEMU `virt` ARM64 kernel from `upstream/kernel-common` (`6.6.118`) and run Phase F/H QEMU boot + failure-injection tests.

### `2026-12-11 16:23 +05:30` — Phase F/H QEMU `virt` Kernel & Failure-Injection Suite (`VERIFIED`)
- **Objective:** Build a minimal `6.6.118` ARM64 QEMU `virt` test kernel and run automated terminal-only boot + failure-injection tests against `stage1.cpio`.
- **Files changed:** Created `scripts/build-qemu-kernel.sh`, `tests/qemu-boot-test.sh`; modified `ROADMAP.md`, `README.md`, `docs/journal.md`.
- **Commands executed:** `./scripts/build-qemu-kernel.sh`, `./tests/qemu-boot-test.sh`.
- **Results:**
  - `build/qemu-kernel/arch/arm64/boot/Image` (`5.1M` ARM64 boot executable Image) built cleanly.
  - `tests/qemu-boot-test.sh` passed all 5 scenarios (`ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED`, exit code `0`):
    1. Happy Path (`stage1` -> `10_SWITCH_ROOT` -> `init` -> `TEST_SHELL_CMD_OK`).
    2. Missing Root Device (`/dev/vdz`) -> `RECOVERY MODE` (`05_INITRAMFS_START`, storage failure).
    3. Missing `/sbin/init` -> `RECOVERY MODE` (`09_ROOT_MOUNTED`, init validation failure).
    4. Corrupted `ext4` image -> `RECOVERY MODE` (`07_ROOT_DETECTED`, mount failure).
    5. Interactive Emergency Shell -> `EMERG_SHELL_OK` & clean reboot.
- **Verification:** `QEMU BOOT SUCCESSFUL` and `RECOVERY TEST SUCCESSFUL` (`VERIFIED` in QEMU `virt`); physical-device boot on `TB330FU` remains `BLOCKED` / `NOT TESTED`.
- **Next task:** Implement Phase C/E full terminal-only `systemd` rootfs (`ext4` image) and/or `vendor_boot` v4 repacker (`scripts/`).

### `2026-12-11 16:43 +05:30` — Terminal-Only Rootfs, Job-Control TTY (`ttyAMA0`), `getty` Login & Non-Root User (`VERIFIED` in QEMU)
- **Objective:** Fix `sh: can't access tty; job control turned off`, add essential userspace utilities, implement `inittab` + `rcS` startup, add non-root user `tb330fu`, and verify all 5 QEMU scenarios.
- **Files changed:** Created `scripts/build-terminal-rootfs.sh`; modified `boot/stage1.sh`, `scripts/qemu-interactive.sh`, `tests/qemu-boot-test.sh`, `README.md`, `docs/journal.md`.
- **Commands executed:** `./scripts/pack-stage1-ramdisk.sh`, `./tests/qemu-boot-test.sh`.
- **Errors encountered & resolved:**
  1. `/dev/ttyAMA0: No such file or directory` — resolved by creating `/dev/ttyAMA0` (`c 204 64`) in `boot/stage1.sh` `make_static_nodes()`.
  2. `login: can't set groups: Operation not permitted` & `sethostname: Operation not permitted` — resolved by removing `4755` on `/bin/busybox` and passing `-E root_owner=0:0` to `mke2fs -d`.
- **Verification:** `ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED` (exit code `0`): `tb330fu login:`, `uid=1000(tb330fu)`, `TEST_SHELL_CMD_OK`, zero `can't access tty` warnings, and all 4 failure-injection scenarios passed. Physical-device boot on `TB330FU` remains `BLOCKED` / `NOT TESTED`.
- **Next task:** Continue host-only Phase B/C/D work (e.g., `vendor_boot` v4 repacker/validator script or full Ubuntu `systemd` `ext4` rootfs builder).

### `2026-12-13 10:17 +05:30` — Stage 1 Audit, Stage 8a Stock Firmware Inventory & ADR-0003 (Arch Linux ARM)
- **Objective:** Audit repository and newly symlinked `firmware/`, perform read-only forensic inventory and `boot`/`vendor_boot` unpacking into `firmware-analysis/`, and formalize the Arch Linux ARM (`aarch64`) distribution decision.
- **Files changed:** Created `scripts/firmware-inventory.py`, `firmware-analysis/inventory/{firmware-inventory.json,firmware-inventory.csv,checksums.sha256}`, `firmware-analysis/reports/{firmware-overview.md,boot-image-analysis.md}`, `docs/decisions/0003-arch-linux-arm-userspace.md`; modified `.gitignore`, `ROADMAP.md`, `README.md`, `docs/journal.md`.
- **Commands executed:** `readlink -f firmware`, `df -h`, `du -sh`, `scripts/check-host.sh`, `python3 scripts/firmware-inventory.py`, `unpack_bootimg`, `avbtool info_image`, `dtc -I dtb -O dts`.
- **Results:**
  - `firmware` symlink verified: `firmware -> /home/ross/extra/TB330FU_firmware -> /mnt/extra/TB330FU_firmware` (`110` files, `11,569,948,925` bytes).
  - Exact identity `VERIFIED` via AVB & kernel strings: `S2003138_261010_ROW`, `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` (built with Clang `r510928`).
  - `vendor_boot.img` v4 has 3 LZ4-legacy fragments (`vendor_ramdisk00` with `151` modules & `fstab.mt6768`, `vendor_ramdisk01` recovery, `vendor_ramdisk02` `init_boot`) and `MT6768` DTB (`11240000.mmc` SD card present in `fstab.mt6768`).
- **Verification:** `VERIFIED` read-only inventory, SHA-256 copy matches, `unpack_bootimg`, `avbtool`, and `dtc`. Original `firmware/` completely untouched.
- **Next task:** Stage 2 — Research & bootstrap Arch Linux ARM (`aarch64`) base rootfs (`scripts/build-archarm-rootfs.sh`) + `/etc/os-release` + `tb330fu-devd` + Pacman kernel protection, then test `systemd` PID 1 in QEMU.

### `2026-12-13 12:42 +05:30` — QEMU `virt` Kernel Rebuilt with `systemd` & `AF_PACKET` Support
- **Objective:** Rebuild `build/qemu-kernel/arch/arm64/boot/Image` (`6.6.118`) with kernel options required by `systemd` and `systemd-networkd` DHCP.
- **Files changed:** `scripts/build-qemu-kernel.sh` (added `CONFIG_DEVTMPFS_MOUNT`, `CONFIG_TMPFS_POSIX_ACL`, `CONFIG_TMPFS_XATTR`, `CONFIG_FHANDLE`, `CONFIG_EPOLL`, `CONFIG_SIGNALFD`, `CONFIG_TIMERFD`, `CONFIG_EVENTFD`, `CONFIG_SHMEM`, `CONFIG_INOTIFY_USER`, `CONFIG_FANOTIFY`, `CONFIG_AUTOFS_FS`, `CONFIG_CGROUPS`, `CONFIG_CGROUP_FREEZER`, `CONFIG_CGROUP_PIDS`, `CONFIG_MEMCG`, `CONFIG_NAMESPACES`, `*NS`, `CONFIG_SECCOMP`, `CONFIG_EXT4_FS_POSIX_ACL`, `CONFIG_EXT4_FS_SECURITY`, `CONFIG_VIRTIO_NET`, `CONFIG_PACKET`, `CONFIG_NETLINK_DIAG`, `CONFIG_SYSVIPC`, `CONFIG_POSIX_MQUEUE`, `CONFIG_PSI`; preserved `.config` for incremental rebuilds when present).
- **Commands executed:** `./scripts/build-qemu-kernel.sh`.
- **Results:** `build/qemu-kernel/arch/arm64/boot/Image` (`7.3M`, `Linux kernel ARM64 boot executable Image, little-endian, 4K pages`) built cleanly with exit code `0`.
- **Verification:** `BUILD SUCCESSFUL` (`VERIFIED`); QEMU `virt` only (not for physical `TB330FU`).

### `2026-12-13 14:08 +05:30` — Stage 2/3 Arch Linux ARM (`aarch64`) Rootfs Bootstrap & `ext4` Directory Checksum Fix
- **Objective:** Replace stalled `ArchLinuxARM-aarch64-latest.tar.gz` mirror download with fast-mirror `pacman` bootstrap (`build/downloads/pkg-cache`), update `stage1` symlink validation, and resolve first QEMU `systemd` boot hang.
- **Files changed:** `scripts/build-archarm-rootfs.sh`, `boot/stage1.sh`, `systemd/tb330fu-usb-ncm.service`, `rootfs/overlay/usr/libexec/tb330fu-zram`, `tests/qemu-archarm-test.sh`.
- **Commands executed:**
  - Benchmarked Arch Linux ARM mirrors (`hu.mirror.archlinuxarm.org`, `de4.mirror`, `mi.us.mirror`, `de.mirror`, `gr.mirror`, `mirror.yandex.ru/archlinux-arm`).
  - `fakeroot pacman ... -Sw` (`149` packages, `114.51 MiB`, SHA-256 verified against `core.db`/`extra.db`).
  - `./scripts/pack-stage1-ramdisk.sh` (`stage1.cpio` `14ce7469...`, `2.8M`).
  - `./scripts/build-archarm-rootfs.sh`, `./tests/qemu-archarm-test.sh`.
- **Errors encountered & resolution:**
  1. Initial `tests/qemu-archarm-test.sh` timed out waiting for `tb330fu login:` (`build/tests/archarm-systemd.log`). Inspection revealed `EXT4-fs warning/error: ext4_dirblock_csum_verify / htree_dirblock_to_tree` on `inode #32752` (`systemd-tmpfiles`) caused by `mke2fs -d` not leaving leaf checksum space, plus `tb330fu-firstboot` blocking `sysinit.target`.
  2. **Fix:** Added `e2fsck -fyD "$OUT_IMG"` after `mke2fs -d` (repaired `inode #32752` htree checksums in Pass 3A), moved `tb330fu-firstboot.service` to `multi-user.target` (`Before=sshd.service`, fast `ed25519` host keygen + `ldconfig` + `update-ca-trust`), and added `ConditionPathExists=/proc/sys/kernel/core_pattern` drop-in for `systemd-coredump.socket`.
- **Results:** `build/archarm-rootfs.ext4` (`2.5G` sparse ext4, `698M` extracted, SHA-256 `24456026ff3ffe03e8420bc9008592fb82fd76da1015f73e14a010c82e9af2b1`) built cleanly (`ARCH_ARM_ROOTFS_BUILD: VERIFIED`).
- **Verification:** Rootfs build and `e2fsck -fyD` `VERIFIED`; live QEMU `systemd` boot test (`task-958`) running.

### `2026-12-13 14:29 +05:30` — Resolved `systemd-firstboot` Interactive Hang & Rebuilt Arch ARM Rootfs
- **Objective:** Diagnose why `tests/qemu-archarm-test.sh` timed out after `e2fsck -fyD`, fix the root cause, and rebuild `build/archarm-rootfs.ext4`.
- **Files changed:** `scripts/build-archarm-rootfs.sh`, `tests/qemu-archarm-test.sh`.
- **Errors encountered & resolution:**
  1. `task-982` (`-cpu cortex-a53`) reached `Update is Completed` cleanly with zero ext4 errors, then stalled because `systemd-firstboot.service` (`Initial Setup`) prompted interactively for a timezone due to missing `/etc/machine-id` and `/etc/localtime`.
  2. **Fix:** Added `/etc/localtime -> ../usr/share/zoneinfo/UTC`, `/etc/machine-id` (`uninitialized`), and `ConditionPathExists=/proc/sys/kernel/core_pattern` drop-ins for `systemd-coredump.socket`, `systemd-coredumpd.service`, and `systemd-coredump-register.service` in `scripts/build-archarm-rootfs.sh`. Switched `tests/qemu-archarm-test.sh` to `-cpu cortex-a53` to avoid TCG pointer-auth overhead.
- **Commands executed:** `bash -n scripts/build-archarm-rootfs.sh && ./scripts/build-archarm-rootfs.sh` (`task-993`), `./tests/qemu-archarm-test.sh` (`task-997`).
- **Results:** `build/archarm-rootfs.ext4` (`0811539bb5d8a466e455cb2002b7824d5089238611d6fed37f0552975e167888`) rebuilt cleanly (`ARCH_ARM_ROOTFS_BUILD: VERIFIED`).
- **Verification:** Rootfs rebuild `VERIFIED`; live QEMU `systemd` boot test (`task-997`) running.

### `2026-12-13 14:37 +05:30` — Diagnosed `systemd-coredumpd` Loop Blocking `sysinit.target`
- **Objective:** Inspect `task-997` boot log and eliminate the `Listen Kernel Core Dump Socket` 90s+ retry loop.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Findings:** `systemd-firstboot` no longer blocks (`Finished Update is Completed` reached), but `systemd-coredumpd.service` (`Listen Kernel Core Dump Socket`) failed and retried with a 97s timeout because `CONFIG_COREDUMP` is disabled in the minimal QEMU `virt` kernel.
- **Resolution:** Masked `systemd-coredump.socket`, `systemd-coredumpd.service`, and `systemd-coredump-register.service` (`/dev/null` symlinks) in `scripts/build-archarm-rootfs.sh`.
- **Next action:** Rebuild `build/archarm-rootfs.ext4` and re-run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 14:48 +05:30` — Reached `Login Prompts` (`getty.target`) in QEMU; Increasing First-Boot Timeout
- **Objective:** Inspect `task-1021` boot log and adjust first-boot TCG timeout in `tests/qemu-archarm-test.sh`.
- **Files changed:** `tests/qemu-archarm-test.sh`.
- **Findings:** `task-1021` cleanly started `tb330fu-devd`, `tb330fu-zram`, `systemd-networkd`, `systemd-logind`, `getty@tty1`, and reached `Login Prompts` (`getty.target`), hitting the `360s` timeout just before `serial-getty@ttyAMA0` printed `tb330fu login:`.
- **Next action:** Re-run `./tests/qemu-archarm-test.sh` with `540s` login timeout.

### `2026-12-13 15:10 +05:30` — Removed Slow `update-ca-trust` from `tb330fu-firstboot`
- **Objective:** Eliminate the 7+ minute `tb330fu-firstboot` hang under QEMU TCG.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Findings:** `task-1043` showed `tb330fu-firstboot` (`update-ca-trust`) running for 7min 54s+ and holding the console spinner. `ldconfig` is already handled by `ldconfig.service`.
- **Resolution:** Streamlined `tb330fu-firstboot` to only create `/var/lib/tb330fu`, `/run/sshd`, and `ed25519` SSH host key.
- **Next action:** Rebuild `build/archarm-rootfs.ext4` and run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 15:23 +05:30` — Reached `Multi-User System` & `OpenSSH Daemon` in QEMU; Extending First-Boot Timeout to `700s`
- **Objective:** Inspect `task-1058` boot log and adjust first-boot `sshd-keygen` timeout.
- **Files changed:** `tests/qemu-archarm-test.sh`.
- **Findings:** `task-1058` finished `SSH Key Generation` (`5min 34s` under TCG), started `OpenSSH Daemon`, and reached `Multi-User System`, `Graphical Interface`, and `SSH Access Available`, hitting `540s` just before `serial-getty@ttyAMA0` emitted `tb330fu login:`.
- **Next action:** Re-run `./tests/qemu-archarm-test.sh` with `700s` timeout.

### `2026-12-13 15:36 +05:30` — Fixed `serial-getty@ttyAMA0` `dev-ttyAMA0.device` Timeout
- **Objective:** Resolve `Timed out waiting for device /dev/ttyAMA0` / `Dependency failed for Serial Getty on ttyAMA0` in `task-1069`.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Findings:** `serial-getty@ttyAMA0.service` has `BindsTo=dev-ttyAMA0.device`, which timed out after 91s in QEMU even though `/dev/ttyAMA0` was already active as the kernel console.
- **Resolution:** Added `/etc/systemd/system/serial-getty@ttyAMA0.service.d/10-no-device-wait.conf` clearing `BindsTo=` and ordering `After=systemd-user-sessions.service getty-pre.target`.
- **Next action:** Rebuild `build/archarm-rootfs.ext4` and run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 15:53 +05:30` — Overrode `serial-getty@ttyAMA0.service` Directly to Bypass `dev-ttyAMA0.device`
- **Objective:** Fix `Timed out waiting for device /dev/ttyAMA0` that persisted in `task-1086`.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Findings:** The `.d/` drop-in did not prevent `BindsTo=dev-ttyAMA0.device` from timing out.
- **Resolution:** Replaced the symlink with a standalone `/etc/systemd/system/serial-getty@ttyAMA0.service` unit without `BindsTo=dev-%i.device`.
- **Next action:** Rebuild `build/archarm-rootfs.ext4` and run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 16:03 +05:30` — Reached `tb330fu login:` & `Password:` on `ttyAMA0` in QEMU
- **Objective:** Inspect `task-1107` boot log and adjust `pam_systemd` first-login timeout.
- **Files changed:** `tests/qemu-archarm-test.sh`.
- **Findings:** `task-1107` reached `Started Serial Getty on ttyAMA0`, printed `TB330FU-Linux (Arch Linux ARM aarch64) 6.6.118 (ttyAMA0)` and `tb330fu login:`, accepted `tb330fu` + `Password:`, and timed out at `30s` while `systemd-logind` / `user@1000.service` was starting under TCG.
- **Next action:** Increase post-password prompt timeout to `120s` and re-run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 16:22 +05:30` — Increased `LOGIN_TIMEOUT` to `300s` for `pam_systemd` Under QEMU TCG
- **Objective:** Resolve `login: timed out after 60 seconds` while `User Manager for UID 1000` (`user@1000.service`) starts during first login.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Findings:** `task-1156` authenticated `tb330fu` and triggered `User Manager for UID 1000`, which exceeded `util-linux` `login`'s default 60s `LOGIN_TIMEOUT` under TCG emulation.
- **Resolution:** Set `LOGIN_TIMEOUT 300` in `/etc/login.defs`.
- **Next action:** Rebuild `build/archarm-rootfs.ext4` and run `./tests/qemu-archarm-test.sh`.

### `2026-12-13 16:35 +05:30` — First Interactive `tb330fu@tb330fu:~$` Shell Reached in Arch Linux ARM (`systemd` PID 1)
- **Objective:** Inspect `task-1171` boot log and adjust command/poweroff wait timeouts in `tests/qemu-archarm-test.sh`.
- **Files changed:** `tests/qemu-archarm-test.sh`.
- **Findings:** `task-1171` booted `systemd` PID 1, started `serial-getty@ttyAMA0`, authenticated `tb330fu` + `Password:`, reached `tb330fu@tb330fu:~$`, printed `/etc/os-release` (`ID=tb330fu-linux`), and executed verification commands; only `proc.wait(timeout=30)` for `sudo poweroff` timed out under TCG.
- **Next action:** Re-run `./tests/qemu-archarm-test.sh` with `120s` poweroff wait to capture full `ARCH_ARM_SYSTEMD_QEMU_TEST: VERIFIED`.

### `2026-12-13 16:46 +05:30` — Verified Arch Linux ARM (`aarch64`) + `systemd` PID 1 Boot & Login in QEMU (`Stage 2/3/4`)
- **Objective:** Record verified `systemd` PID 1 boot, `serial-getty@ttyAMA0` login, and interactive `tb330fu@tb330fu:~$` shell in QEMU `virt`.
- **Files changed:** `tests/qemu-archarm-test.sh`, `ROADMAP.md`, `README.md`, `docs/journal.md`.
- **Verification (`task-1182`, `build/tests/archarm-systemd.log`):**
  - `systemd 262.2-1-arch` booted as PID 1 (`1 systemd`), `263` units loaded, `0` queued jobs.
  - `tb330fu-devd`, `tb330fu-zram`, `tb330fu-firstboot`, `systemd-networkd`, `systemd-logind`, `sshd`, `getty@tty1`, and `serial-getty@ttyAMA0` started.
  - Logged in as non-root user `tb330fu` at `tb330fu login:`, verified `/etc/os-release` (`ID=tb330fu-linux`, `PRETTY_NAME="TB330FU-Linux (Arch Linux ARM aarch64)"`), `ps -p 1 -o pid=,comm=` (`1 systemd`), and `systemctl status`.
  - Fixed `tests/qemu-archarm-test.sh` marker echo (`"ARCH_SYSTEMD_""VERIFY_DONE"`) and clean `proc.terminate()`.
- **Remaining:** Physical-device boot on `TB330FU` remains `BLOCKED` / `NOT TESTED ON PHYSICAL DEVICE`.
- **Next action:** Commit Stage 2/3/4 Arch Linux ARM + `systemd` milestone, then proceed to Stage 8b/9/12 stock firmware forensics (`vendor_dlkm.img` / DTB / dual-boot feasibility).

### `2026-12-13 16:58 +05:30` — Updated `README.md` & Pushed to GitHub
- **Objective:** Expand `README.md` for repository viewers with accurate architecture, layout, quick-start, and evidence-based status, then push to `origin/master` per user request.
- **Files changed:** `README.md`, `ROADMAP.md`, `docs/journal.md`.
- **Next action:** Proceed to Stage 8b stock firmware forensics (`vendor_dlkm.img` EROFS, `vendor_ramdisk00` `.ko` modules, and `boot/kernel` ABI).

### `2026-12-13 16:59 +05:30` — Stage 8b `vendor_ramdisk00` Module & Kernel ABI Forensics
- **Objective:** Inspect `vendor_ramdisk00/lib/modules/` (`171` `.ko` files), `modules.load`, and `modinfo` `vermagic`.
- **Files changed:** `firmware-analysis/reports/kernel-analysis.md`, `docs/journal.md`.
- **Results:** Verified `vermagic: 6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64` and cataloged early-boot MediaTek modules (`mtk-mmc.ko`, `mediatek-drm.ko`, `musb_hdrc.ko`, `clk-mt6768.ko`, `pinctrl-mt6768.ko`, `mtk-pmic-wrap.ko`, `mt6358_battery.ko`, `mt6370-charger.ko`).
- **Next action:** Commit `firmware-analysis/reports/kernel-analysis.md`, then inspect `vendor_dlkm.img` (EROFS) and `vendor_boot/dtb` (`MT6768`).

### `2026-12-13 17:00 +05:30` — Updated `scripts/qemu-interactive.sh` for Arch Linux ARM (`systemd` PID 1)
- **Objective:** Update interactive QEMU launcher to boot `build/archarm-rootfs.ext4` with `systemd` PID 1, `virtio-net`, and host SSH forwarding (`127.0.0.1:22222`).
- **Files changed:** `scripts/qemu-interactive.sh`, `docs/journal.md`.
- **Verification:** `bash -n scripts/qemu-interactive.sh` passed.

### `2026-12-13 17:22 +05:30` — Stage 8B Priorities 1–4 Complete (`422` Modules, Kernel Version Discrepancy, `vendor_boot` v4, `vendor_dlkm`)
- **Objective:** Verify prior Stage 8b results, resolve `g0393b5aebcd1` vs `gf9c84f40b6ba-ab14657223` discrepancy, unpack `vendor_dlkm`/`system_dlkm`/`odm_dlkm`, analyze all `422` stock `.ko` modules, and document `vendor_boot` v4 + `*_dlkm`.
- **Files changed:** Created `scripts/analyze-firmware-modules.py`, `firmware-analysis/inventory/{kernel-modules.json,kernel-modules.csv}`, `firmware-analysis/reports/{kernel-version-compatibility.md,kernel-modules-full-analysis.md,kernel-module-dependencies.md,vendor-boot-v4-deep-analysis.md,vendor-dlkm-analysis.md}`; updated `docs/journal.md`.
- **Key verified findings:**
  - `boot-debug.img` (`6.6.118-android15-8-g0393b5aebcd1-4k`) matches all `171` `vendor_ramdisk00` + `173` `vendor_dlkm` modules (`vermagic` & `build.prop`), while `boot.img` + `system_dlkm.img` (`78` signed `.ko`s) carry Google's certified GKI `ab14657223`.
  - Recovered `Module.symvers` (`8,961` exports in `boot.img`, `16,163` in `boot-debug.img`) -> **`0` CRC mismatches** across `8,828` common symbols and **`0` unresolved/mismatched symbols** across all `344` vendor `.ko` modules!
  - `upstream/kernel-common/kernel/module/version.c:79-88` (`same_magic`) skips `UTS_RELEASE` whenever `CONFIG_MODVERSIONS=y` CRCs exist.
  - `kernel/stock.config` is an exact byte match to `boot.img` `IKCONFIG`.
  - Shallow-cloned `upstream/nevedoma-zverushka` and `upstream/tb330fu-ubuntu` for cross-reference.
- **Safety:** Original `firmware/` symlink untouched; all work performed on SHA-256-verified copies.
- **Next action:** Commit Priorities 1–4 reports/inventories, then complete Priorities 5–9 reports (DTB/DTBO, firmware blobs, Android init, Arch Linux ARM mapping, Kconfig diff, and dual-boot feasibility).

### `2026-12-13 17:25 +05:30` — Stage 8B Complete: Priorities 5–9 (`DTB/DTBO`, Firmware Blobs, Android Init, Arch ARM Mapping, Kconfig Diff, Dual-Boot Feasibility)
- **Objective:** Complete all remaining Stage 8B forensic analyses and map every stock subsystem to Arch Linux ARM (`aarch64`).
- **Files changed:** Created `scripts/analyze-device-tree.py`, `firmware-analysis/inventory/{device-tree-nodes.json,firmware-blobs.json}`, `firmware-analysis/reports/{device-tree-deep-analysis.md,device-tree-driver-mapping.md,hardware-firmware-dependencies.md,android-hardware-initialization.md,arch-linux-hardware-integration.md,kernel-config-requirements.md,dual-boot-technical-feasibility.md}`; updated `ROADMAP.md`, `docs/journal.md`.
- **Key verified findings:**
  - `vendor_boot/dtb.dts` (`6,459` lines) + `dtbo/overlay_0.dts` (`1,914` lines) -> `548` parsed DT/DTBO nodes: `6×A55 + 2×A75`, `13040000.mali`, `11230000.mmc` (`eMMC`), `11240000.mmc` (`SD`, `status="okay"`), `11200000.usb0` (`musb` USB 2.0 ONLY — no USB 3.0 / DP Alt-Mode), `hx83102j`/`nt36523n` DSI panels, `himax,hxcommon`/`novatek,NVT-ts-spi` touch, `hid-over-i2c` `@60` keyboard, 4× `aw883xx_smartpa`, `mt6631`/`soc1_0` CONNSYS.
  - Extracted & hashed `26` `/vendor/firmware/` blobs and linked them directly to `.ko` string references (`himax_mmi.ko`, `nvt_36523n.ko`, `snd-soc-aw883xx.ko`, `wlan_drv_gen4m_6768.ko`, `wmt_drv.ko`, `ccu_isp4.ko`, `fmradio_drv_mt6631.ko`).
  - Verified `kernel/stock.config` lacks `CONFIG_FHANDLE`, `CONFIG_POSIX_MQUEUE`, `CONFIG_PID_NS`, `CONFIG_IPC_NS`, `CONFIG_USER_NS`, `CONFIG_TMPFS_POSIX_ACL`, `CONFIG_TMPFS_XATTR`, `CONFIG_DEVTMPFS` — confirming `tb330fu-ubuntu` `tb330fu.config` (`23` deltas) and proving a custom `6.6.118` kernel build (preserving `__kcrctab` CRCs) is required for `systemd` + stock modules.
  - Verified `lk.img` loads boot images from eMMC only (not microSD/USB), and `userdata` (`mmcblk0p52`) is AES-256 `f2fs` `inlinecrypt` — making Slot `_b` (or `stage1` chainload) + microSD (`11240000.mmc` `mmcblk1p1`) the safest Android-preserving dual-boot target (`NOT TESTED ON PHYSICAL TABLET`).
- **Safety:** Original `firmware/` symlink and physical tablet completely untouched; no binaries or blobs staged in Git.
- **Next action:** Commit Priorities 5–9 reports/inventories (`master`), then proceed to Stage 7 (`tb330fu-update`) or Stage 9/Phase 3 CRC-preserving `TB330FU` `6.6.118` kernel build.

### `2026-12-13 17:58 +05:30` — Phase 3B Kconfig Delta, `modules_prepare`, Offline ABI Script & QEMU Regression (`VERIFIED`)
- **Objective:** Align roadmap to Full Android Replacement, create CRC-preserving `kernel/tb330fu-arch.fragment`, validate `modules_prepare`, build offline `verify-kernel-abi.py`, and re-verify QEMU regression suite.
- **Files changed:** Created `kernel/tb330fu-arch.fragment`, `scripts/build-tb330fu-kernel.sh`, `scripts/verify-kernel-abi.py`, `docs/{kernel-abi-compatibility.md,kernel-config-delta.md,kernel-build-strategy.md}`; modified `tests/qemu-boot-test.sh`, `ROADMAP.md`, `docs/journal.md`.
- **Commands executed:**
  - `python3 scripts/verify-kernel-abi.py firmware-analysis/extracted/kernel-data/boot-debug/Module.symvers` -> `0` broken/mismatched imports across all `344` vendor `.ko` modules (`system_dlkm` exports `rfkill.ko`/`libarc4.ko` included).
  - `./scripts/build-tb330fu-kernel.sh --prepare-only` -> `Prepared kernelrelease: 6.6.118-android15-8-g0393b5aebcd1-4k`, `TB330FU_KERNEL_PREPARE: VERIFIED`.
  - `./tests/qemu-boot-test.sh` -> fixed `sleep 8` -> `sleep 12` race on `7.3M` QEMU kernel -> `ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED` (5/5 passed).
- **Verification:** `Kconfig` merge/`modules_prepare`, stock `Module.symvers` CRC closure, and all 5 QEMU regression scenarios `VERIFIED`. Full `build/tb330fu-kernel` `Image` + `vmlinux.symvers` compilation starting next.

### `2026-12-13 18:59 +05:30` — Phase 3B Host Tooling Fix: OpenSSL 4.1.1 `certs/extract-cert.c` `OPENSSL_NO_ENGINE` Patch (`IN PROGRESS`)
- **Objective:** Resolve the host `HOSTCC certs/extract-cert` link failure encountered during the first full `build/tb330fu-kernel` `Image` build (`task-1473`) and resume incremental compilation.
- **Root cause & error:**
  - Host Arch Linux OpenSSL (`4.1.1`) defines `OPENSSL_NO_ENGINE` in `/usr/include/openssl/configuration.h` and omits `ENGINE_*` symbols from `libcrypto`.
  - `upstream/kernel-common/certs/extract-cert.c` only guarded `#ifdef OPENSSL_IS_BORINGSSL`, causing `ld.lld: error: undefined symbol: ENGINE_load_builtin_engines` (`ENGINE_by_id`, `ENGINE_init`, `ENGINE_ctrl_cmd_string`, `ENGINE_ctrl_cmd`), whereas `scripts/sign-file.c` already checked `OPENSSL_NO_ENGINE`.
- **Files changed:**
  - Created `kernel/patches/extract-cert-openssl-no-engine.patch` (guards `<openssl/engine.h>` with `#ifndef OPENSSL_NO_ENGINE` and the `pkcs11:` branch with `#if defined(OPENSSL_IS_BORINGSSL) || defined(OPENSSL_NO_ENGINE)`).
  - Updated `scripts/build-tb330fu-kernel.sh` to apply all `kernel/patches/*.patch` with strict `--check` / `--reverse --check` validation and skip rewriting `.config` when `kernel/stock.config` and `kernel/tb330fu-arch.fragment` are unchanged so Kbuild resumes incrementally.
- **Verification:** `certs/extract-cert`, `certs/signing_key.x509`, and `certs/built-in.a` compiled and linked cleanly in `task-1524`; `Image` build is currently progressing incrementally (`mm/` and `kernel/bpf/`).
- **Next action:** Wait for `task-1524` to complete `Image` + `vmlinux.symvers`, inspect `scripts/verify-kernel-abi.py` CRC results across all 344 vendor `.ko` modules, finalize Phase 3B docs, and commit.

### `2026-12-13 22:54 +05:30` — Phase 3B Complete: TB330FU `6.6.118` Kernel `Image` Built & Offline Vendor ABI Verified (`VERIFIED`)
- **Objective:** Complete full `build/tb330fu-kernel/arch/arm64/boot/Image` compilation and run offline symbol CRC verification against stock `boot.img`, `boot-debug.img`, and all `344` stock vendor `.ko` modules.
- **Errors encountered & resolved:**
  1. Initial `build-tb330fu-kernel.sh` run (`task-1524`, ~3h 58m total incremental compile) completed `Image` (`35M`) and `vmlinux.symvers` (`985K`, `16,382` exports), but `verify-kernel-abi.py` flagged `73` broken vendor imports on `trace_event_buffer_commit`, `trace_handle_return`, and `__trace_puts` (`build=00000000`).
  2. Root cause: `kernel/trace/trace.o` had been compiled during an earlier interrupted `-j2` run before `cmd_gen_symversions_c` appended `#SYMVER` CRCs to `kernel/trace/.trace.o.cmd`.
  3. Resolution: Recompiled `kernel/trace/trace.o` cleanly (verifying all `#SYMVER` CRCs such as `0x1eb8692f`, `0x2d41e6f5`, `0x7381287f`, `0x2a1f1757`), then re-ran `./scripts/build-tb330fu-kernel.sh` (`task-1608`).
- **Verification results (`TB330FU_KERNEL_BUILD_AND_ABI: VERIFIED`):**
  - `build/tb330fu-kernel/arch/arm64/boot/Image`: `35M`, `Linux kernel ARM64 boot executable Image, little-endian, 4K pages`, `kernelrelease: 6.6.118-android15-8-g0393b5aebcd1-4k`.
  - `build/tb330fu-kernel/vmlinux.symvers`: `985K`, `16,382` exported symbols.
  - vs. stock `boot.img` (`8,961` exports): `common=8961`, **`crc_mismatch=0`**, **`removed=0`**, `added=7421`.
  - vs. stock `boot-debug.img` (`16,163` exports): `common=16146`, `crc_mismatch=7` (unused by vendor `.ko`s), `removed=17` (unused Android vendor hooks/tracepoints + `qdisc_warn_nonwc` + `virtio_transport_max_vsock_pkt_buf_size`), `added=236`.
  - Vendor `.ko` `__versions` check (`344` modules: `171` `vendor_ramdisk00` + `173` `vendor_dlkm`, with `system_dlkm` `rfkill.ko`/`libarc4.ko`): **`broken/mismatched imports: 0`**.
- **Files changed:** Created `kernel/patches/extract-cert-openssl-no-engine.patch`; updated `scripts/build-tb330fu-kernel.sh`, `docs/kernel-abi-compatibility.md`, `docs/kernel-build-strategy.md`, `firmware-analysis/reports/kernel-version-compatibility.md`, `ROADMAP.md`, `docs/journal.md`.
- **Remaining uncertainties:** `NOT TESTED ON PHYSICAL DEVICE` — runtime `modprobe`, `kCFI` indirect-call hashes, `boot`/`vendor_boot` v4 packing, and real MediaTek hardware probe remain unverified until stock firmware recovery is secured and device testing is approved.
- **Next logical task:** Stage 2 / Stage 3 — build the minimal Arch Linux ARM (`aarch64`) `systemd` PID 1 rootfs and validate it in QEMU (`tests/qemu-boot-test.sh`).

### `2026-12-14 00:48 +05:30` — Stage 2 & Stage 3 Re-Verification (`Arch Linux ARM` + `systemd` PID 1 in QEMU) & Roadmap Sync (`VERIFIED`)
- **Objective:** Independently re-verify Stage 2 (Arch Linux ARM `aarch64` rootfs) and Stage 3 (`systemd` as PID 1 in QEMU) via `tests/qemu-archarm-test.sh`, and synchronize `ROADMAP.md` with observed evidence.
- **Command executed:** `./tests/qemu-archarm-test.sh` (`task-1660`, booted `build/qemu-kernel/arch/arm64/boot/Image` + `build/boot/stage1.cpio` + disposable copy of `build/archarm-rootfs.ext4`).
- **Observed results (`ARCH_ARM_SYSTEMD_QEMU_TEST: VERIFIED`):**
  - `/etc/os-release` identity: `ID=tb330fu-linux`.
  - PID 1: `systemd 262.2-1`.
  - Active services (`systemctl is-active`): `systemd-journald`, `systemd-udevd`, `systemd-logind`, `systemd-networkd`, `sshd`, `tb330fu-devd` — all `active`.
  - Non-root user `tb330fu` login + `sudo id` -> `uid=0(root) gid=0(root) groups=0(root)`.
  - `pacman -Q systemd pacman bash openssh` -> `systemd 262.2-1`, `pacman 7.1.0.r9.g54d9411-4`, `bash 5.3.20-1`, `openssh 10.6p2-1`; `IgnorePkg = linux-aarch64 linux-aarch64-headers tb330fu-kernel`.
  - Network (`ip -brief addr show`): `eth0 UP 10.0.2.15/24`.
- **Files changed:** Updated `ROADMAP.md` (Stages 2–6 status) and `docs/journal.md`.
- **Remaining risks/notes:** All results above are on QEMU `virt` (`NOT TESTED ON PHYSICAL DEVICE`). Online `pacman -Syu` inside QEMU was not exercised in this automated test.
- **Next logical task:** Stage 7 (`tb330fu-update` signed update system), Stage 10 (`tb330fu-hwtest`), or Android `boot.img` / `vendor_boot.img` v4 packaging & offline validation for `build/tb330fu-kernel/arch/arm64/boot/Image`.

### `2026-12-14 00:54 +05:30` — Stage 7 (`tb330fu-update`), Stage 10 (`tb330fu-hwtest`), & Offline Boot v4 Packaging (`VERIFIED`)
- **Objective:** Implement and test Stage 7 (`tb330fu-update` Ed25519-signed update & rollback manager), Stage 10 (`tb330fu-hwtest` 17-subsystem diagnostic tool), and offline Android Boot Image v4 packaging/validation for `build/tb330fu-kernel/arch/arm64/boot/Image`.
- **Files created/modified:**
  - `rootfs/overlay/usr/local/sbin/tb330fu-update` (pure Bash + OpenSSL Ed25519 + `sha256sum` + `tar`; verifies signatures, SHA-256, category separation, `--allow-boot-artifacts` guard, backup & rollback).
  - `scripts/make-update-bundle.sh` & `tests/test-tb330fu-update.sh`.
  - `rootfs/overlay/usr/local/bin/tb330fu-hwtest` (17-subsystem read-only diagnostic CLI with `--json` output).
  - `scripts/build-archarm-rootfs.sh` (installs `rootfs/overlay/usr/local/{sbin,bin}/*` into rootfs builds).
  - `scripts/pack-tb330fu-boot.sh` & `tests/validate-tb330fu-boot.sh`.
  - Updated `ROADMAP.md` (Stages 7 & 10) and `docs/journal.md`.
- **Verification results:**
  - `./tests/test-tb330fu-update.sh` -> `TB330FU_UPDATE_SUITE: VERIFIED` (5/5: valid verify, tampered payload reject, tampered signature reject, apply+backup, rollback restore).
  - `./rootfs/overlay/usr/local/bin/tb330fu-hwtest` & `--json | python3 -m json.tool` -> `PASS=13 WARN=4 FAIL=0 (17 subsystems)` (`HWTEST_VERIFIED`).
  - `./scripts/pack-tb330fu-boot.sh` & `./tests/validate-tb330fu-boot.sh` -> `build/tb330fu-boot/boot.img` (`14,819,328` bytes, `ANDROID!` v4, `ramdisk size: 0`, unpacked `Image` SHA-256 `d0d372f3243a7e90b1226760a33026bb1f02afc1d23540a11ffb6b7e7495dd23` matches `build/tb330fu-kernel/arch/arm64/boot/Image`) -> `TB330FU_BOOT_PACK: VERIFIED`, `TB330FU_BOOT_VALIDATE: VERIFIED`.
- **Safety:** Host-only artifacts in `build/tb330fu-boot/` and `build/tests/`; `firmware/` and physical tablet completely untouched (`NOT TESTED ON PHYSICAL DEVICE`).
- **Next logical task:** Integrate `tb330fu-update` / `tb330fu-hwtest` into a fresh `build/archarm-rootfs.ext4` when ready, or research `vendor_boot` v4 `vendor_ramdisk02` (`init_boot`) packaging offline.

### `2026-12-14 01:12 +05:30` — Stage 11A/B/C/H: Upgraded `stage1.sh` Initramfs, Failure Classification & Recovery Suites (`VERIFIED IN QEMU`)
- **Objective:** Upgrade `boot/stage1.sh` with ordered Stage 11 boot markers, `devtmpfs` mount (with `tmpfs` fallback), `UUID=`/`PARTUUID=`/`LABEL=` root resolution, explicit failure codes (`ERR_*`), ELF dynamic linker validation, `/run/tb330fu-boot.log` handoff, and 8-action Emergency Recovery; validate in QEMU.
- **Files created/modified:**
  - Modified `boot/stage1.sh`, `tests/qemu-boot-test.sh`.
  - Created `tests/test-initramfs.sh`, `tests/test-recovery.sh`.
- **Verification results:**
  - `./scripts/pack-stage1-ramdisk.sh` -> `STAGE1_RAMDISK_VALIDATION: VERIFIED` (`2.8M` `.cpio`, `1.7M` `.cpio.lz4`).
  - `./tests/qemu-boot-test.sh` -> `ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED` (5/5 scenarios: normal boot + non-root login + TTY job control, `ERR_NO_STORAGE`, `ERR_MISSING_INIT`, `ERR_CORRUPT_FS`, interactive emergency shell).
  - `./tests/test-initramfs.sh` -> `TEST_INITRAMFS_SUITE: VERIFIED` (`root=UUID=...` + `/run/tb330fu-boot.log` handoff, `root=LABEL=...`, wrong UUID `ERR_ROOT_NOT_FOUND`).
  - `./tests/test-recovery.sh` -> `TEST_RECOVERY_SUITE: VERIFIED` (`ERR_UNSUPPORTED_FS`, `ERR_INVALID_ROOT_META`, `ERR_MISSING_SHLIB`, interactive poweroff).
- **Safety:** Host/QEMU `virt` verification only (`NOT TESTED ON PHYSICAL DEVICE`).
- **Next action:** Batch 2 — upgrade `tb330fu-hwtest` (Stage 11F evidence-based status categories) and `tests/test-update-recovery.sh` + `tests/test-firstboot.sh` (Stage 11G/H).

### `2026-12-14 01:30 +05:30` — Stage 11 Complete: First-Boot, `tb330fu-hwtest`, `tb330fu-update` Recovery, & Documentation (`VERIFIED IN QEMU` / `VERIFIED ON HOST`)
- **Objective:** Complete Stage 11F (`tb330fu-hwtest` evidence-based statuses), Stage 11G/H (`test-update-recovery.sh`, `test-firstboot.sh` with `-nic none`), `/run/tb330fu-boot.log` `systemd` handoff fix, and all 9 Stage 11 `docs/` specifications + `README.md` / `ROADMAP.md` / `journal.md`.
- **Root cause & fix during `test-firstboot.sh`:**
  - `systemd` mounts a fresh `tmpfs` over `/run`, hiding `/newroot/run/tb330fu-boot.log` written on ext4.
  - Fixed `boot/stage1.sh` to mount `tmpfs` on `/newroot/run` before writing `/newroot/run/tb330fu-boot.log` (standard initramfs practice so `systemd` reuses `/run`).
- **Verification results:**
  - `./rootfs/overlay/usr/local/bin/tb330fu-hwtest --json | python3 -m json.tool` -> valid JSON, 17 subsystems with `NOT_PRESENT` / `DETECTED` / `DRIVER_LOADED` / `FUNCTIONAL` / `FAILED` / `UNTESTED` statuses.
  - `./tests/test-update-recovery.sh` -> `TEST_UPDATE_RECOVERY_SUITE: VERIFIED` (incomplete bundle rejection, `boot-artifacts` guard, rollback).
  - `./tests/test-initramfs.sh` -> `TEST_INITRAMFS_SUITE: VERIFIED` (`UUID=`, `LABEL=`, `ERR_ROOT_NOT_FOUND`, `/run/tb330fu-boot.log`).
  - `./tests/test-firstboot.sh` -> `TEST_FIRSTBOOT_SUITE: VERIFIED` (`-nic none`, `/run/tb330fu-boot.log` handoff `RECOVERY_STATUS=NONE`, `systemd` PID 1, non-root `tb330fu` login + `sudo id`).
- **Files created/modified:**
  - Modified `boot/stage1.sh`, `rootfs/overlay/usr/local/bin/tb330fu-hwtest`, `README.md`, `ROADMAP.md`, `docs/journal.md`.
  - Created `tests/test-update-recovery.sh`, `tests/test-firstboot.sh`, and 9 docs under `docs/` (`first-boot-architecture.md`, `initramfs-design.md`, `emergency-recovery.md`, `systemd-integration.md`, `remote-recovery.md`, `boot-failure-testing.md`, `storage-architecture.md`, `boot-image-integration.md`, `installation-readiness.md`).
- **Physical device status:** `NOT TESTED ON PHYSICAL DEVICE` (`BLOCKED` until stock firmware recovery is verified and device testing is approved).
- **Next logical milestone:** Offline `vendor_boot.img` v4 repacking/validation (`vendor_ramdisk02` swap in a working copy) + securing verified stock firmware restoration path before any physical tablet test.

### `2026-12-14 10:42 +05:30` — Stage 12 Complete: Stock Recovery Engineering & Offline `vendor_boot` v4 Packaging (`VERIFIED ON HOST` / Physical `NO-GO`)
- **Objective:** Establish stock firmware completeness & recovery plan, analyze Android Boot v4 / `vendor_boot` v4 (`vendor_ramdisk02` swap), implement deterministic `vendor_boot` v4 repacker & validator, run synthetic/working-copy round-trip tests, and issue a formal installation readiness decision.
- **Files created/modified:**
  - Created `scripts/repack-vendor-boot-v4.py`, `scripts/validate-vendor-boot-v4.sh`, `tests/test-vendor-boot-v4.sh`.
  - Created `firmware-analysis/reports/{stock-firmware-completeness.md,stock-firmware-recovery-plan.md,recovery-completeness-matrix.md,tb330fu-boot-chain-deep-analysis.md,vendor-boot-v4-structure.md,boot-image-integration-plan.md}`.
  - Created/updated `docs/{native-installation-architecture.md,stock-recovery-procedure-research.md,vendor-boot-v4-engineering.md,installation-readiness.md}`, `README.md`, `ROADMAP.md`, `docs/journal.md`.
- **Verification results:**
  - `./tests/test-vendor-boot-v4.sh` -> `TEST_VENDOR_BOOT_V4_SUITE: VERIFIED` (synthetic valid v4, 9 negative corruption tests, working-copy no-op round-trip, and `vendor_ramdisk02` `stage1.cpio.lz4` swap preserving `vendor_ramdisk00`, `recovery`, and `DTB`).
  - Generated & validated `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`26,738,688` B, `sha256=c9fb1b7c0dac2a19afedb5b6a2898dd229aef01cc6d8c343f9580b130ec4a741`, `VENDOR_BOOT_V4_VALIDATION: VERIFIED`).
- **Safety & Readiness:** Original `firmware/` (`11G`, `/mnt/extra/TB330FU_firmware`) and physical tablet completely untouched. Formal Stage 12I decision: **`NO-GO`** (`BLOCKED` / `NOT TESTED ON PHYSICAL DEVICE`) until bootloader unlock eligibility and Windows SP Flash / Software Fix detection are verified with explicit user approval.

### `2026-12-14 10:52 +05:30` — Stage 13 Complete: Stock Recovery Feasibility & Restoration Path Verification (`VERIFIED ON HOST` / Level 3 / `NO-GO`)
- **Objective:** Evaluate all 4 stock recovery routes (Lenovo Software Fix, Fastboot, MediaTek SP Flash Tool, lower-level BROM/Preloader), audit `firmware/` security config, classify recovery readiness (`Level 0–5`), and issue a formal `GO / CONDITIONAL GO / NO-GO` installation decision.
- **Key verified findings:**
  - `firmware/efuse_dump.txt`: `sbc_en=on`, `daa_en=on`, `sla_en=on`, `pl_ar_en=off`; `firmware/sla.log` shows RSA-2048 SLA challenge (`SLA version: V01.00! Compare OK!`).
  - `firmware/image/` has `preloader_barley_row_wifi.bin`, `lk.img`, `boot.img`, `vendor_boot.img` (embedding `vendor_ramdisk01` recovery & `vendor_ramdisk02` init_boot), `dtbo.img`, `vbmeta*`, `super.img`, `userdata.img`, `tee/gz/scp/spmfw/sspm/md1img`, and encrypted `MT6768_Android_scatter.t`/`.x`.
  - Official Lenovo `ht102605` documents Windows 10/11 Software Fix Rescue; `Grohle/de-roo-m11` (`17.0.502_ST_261010`) reports `fastboot flashing unlock` is absent on `TB330FU` A15 `lk` (`Sn Image Auth fail` without Lenovo `sn.img`).
  - Host `fastboot version 37.0.0p1-android-tools` is read-only on locked `lk` (`ro.boot.flash.locked=1`).
- **Files created/modified:**
  - Created 7 reports in `firmware-analysis/reports/`: `lenovo-software-fix-compatibility.md`, `fastboot-recovery-feasibility.md`, `mtk-sp-flash-tool-analysis.md`, `official-recovery-mechanisms.md`, `recovery-failure-decision-tree.md`, `recovery-readiness-assessment.md`, `stock-firmware-restoration-evidence.md`.
  - Updated `docs/installation-readiness.md`, `docs/stock-recovery-procedure-research.md`, `README.md`, `ROADMAP.md`, `docs/journal.md`.
- **Readiness & Decision:** **Level 3** (Restoration procedure documented; `Level 4/5` not achieved). Installation decision: **`NO-GO`** (`NOT TESTED ON PHYSICAL DEVICE`).

### `2026-12-14 11:13 +05:30` — Stage 14 Complete: Recovery Tool Verification, Auth Analysis & Readiness Reassessment (`Level 1` / `NO-GO`)
- **Objective:** Resolve Stage 13's scatter-file discrepancy, evaluate `SBC`/`DAA`/`SLA` authentication evidence, assess `flash.xml` `FormatAll` risk, separate official vs. community Software Fix & Fastboot evidence, and honestly reassess recovery readiness.
- **Key verified findings:**
  - `firmware/Rescue.cmd` calls `MT6768_Android_scatter.txt`, which does not exist in `firmware/` (only encrypted binary `MT6768_Android_scatter.t` / `.x` exist; `flash.xml` has no `<scatter>` tag).
  - `firmware/flash.xml` specifies `FIRMWARE_UPGRADE` + `FormatAll` (`validation="false"`) + `<da-download-all />`; because scatter exclusions are encrypted, `nvram`/`nvcfg`/`nvdata`/`persist` preservation cannot be independently verified—making blind execution unsafe.
  - `efuse_dump.txt` (`sbc_en=on`, `daa_en=on`, `sla_en=on`) + `sla.log` (`Compare OK!`) confirm local RSA-2048 SLA logic in `SLA_Challenge.dll`, but do **not** prove live tablet BROM/DAA/SLA handshake or offline capability.
  - Corrected readiness level from Stage 13's `Level 3` down to **Level 1** (`Level 0` firmware inventory complete; `Level 2–3` incomplete).
- **Files created/modified:**
  - Created `firmware-analysis/reports/{scatter-file-discrepancy-analysis.md,mtk-authentication-deep-analysis.md,sp-flash-formatall-risk-analysis.md,lenovo-rescue-verification-analysis.md,fastboot-unlock-eligibility-analysis.md,recovery-readiness-reassessment.md}`; updated `firmware-analysis/reports/recovery-failure-decision-tree.md`.
  - Updated `docs/{installation-readiness.md,stock-recovery-procedure-research.md,journal.md}`, `README.md`, `ROADMAP.md`.
- **Installation decision:** **`NO-GO`** (`NOT TESTED ON PHYSICAL DEVICE`).

### `2026-12-14 12:15 +05:30` — Host Release Artifacts (`TB330FU_RELEASE_ARTIFACTS: VERIFIED`) & Stage 15A Live Wireless ADB Hardware Reconnaissance (`VERIFIED FROM LIVE ANDROID ADB`)
- **Objective:** Integrate `346` stock modules + `26` `/lib/firmware/` blobs + `journald` `128M` cap + deterministic `UUID`/`LABEL` into `build/archarm-rootfs.ext4`, validate all release artifacts (`build/release/SHA256SUMS`), and perform strictly read-only Stage 15A live ADB reconnaissance on the physical `TB330FU`.
- **Host-side artifacts verified (`./scripts/verify-release-artifacts.sh` -> `TB330FU_RELEASE_ARTIFACTS: VERIFIED`):**
  - `build/archarm-rootfs.ext4` (`2.5G`, `UUID=7b330f01-a111-4000-8000-000000000001`, `LABEL=TB330FU_ROOT`, `e2fsck -fn` clean).
  - `build/tb330fu-boot/boot.img` (`14,819,328` B v4), `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`26,738,688` B v4), `build/tb330fu-kernel/arch/arm64/boot/Image` (`35M`), `vmlinux.symvers` (`0` broken vendor imports).
- **Stage 15A live ADB findings (read-only; serial/IP/MAC redacted; raw dumps gitignored in `firmware-analysis/android-live/`):**
  - `TB330FU` (`barley_row_wifi`), `MT8786V/N` (`6×A55 + 2×A75`), `3,905,668 kB` RAM, Android `15` (`17.0.502_ST_261010`), `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`.
  - Display: `1200×1920` @ `90.00 Hz`, `Mali-G52 MC2` (`OpenGL ES 3.2 v1.r49p1`, `ro.hardware.vulkan=mali`).
  - Input: `NVTCapacitiveTouchScreen` (`nvt_36523n.ko`), `lenovo-stylus`, `hall_irq`, `mt6768-mt6358 Headset Jack`, `mtk-pmic-keys`, `mtk-kpd`.
  - USB-C UDC: `musb-hdrc` (`11200000.usb0`, USB 2.0 OTG); Wi-Fi/BT: `wlan0` (`wlan_drv_gen4m_6768.ko` + `wmt_drv.ko` + `bt_drv_connac1x.ko`); Audio: `mt6768_mt6358.ko` + `snd_soc_aw883xx.ko`; Power: `battery` (`7-0055`, ~`7040 mAh`) + `mt6370` (`7-006a`); `390` live `/proc/modules`; `2` cameras (`ccu_isp4`) & `18` sensors (`hf_manager`) deferred.
- **Files created/modified:**
  - Modified `.gitignore`, `scripts/build-archarm-rootfs.sh`, `rootfs/overlay/usr/local/bin/tb330fu-hwtest`, `tests/qemu-archarm-test.sh`, `docs/installation-readiness.md`, `README.md`, `ROADMAP.md`, `docs/journal.md`.
  - Created `scripts/verify-release-artifacts.sh`, `docs/physical-device-preflight.md`, `docs/adb-hardware-reconnaissance.md`, and 14 reports under `firmware-analysis/reports/` (`live-*.md`, `android-hal-dependency-analysis.md`, `tb330fu-linux-hardware-compatibility-matrix.md`).
- **Safety:** Physical tablet unmodified (`NOT TESTED ON PHYSICAL LINUX`, flashing remains `NO-GO`).

### `2026-12-14 12:27 +05:30` — Stage 15B Complete: Driver Integration Audit, 25-Subsystem `tb330fu-hwtest`, USB-C/Modules Config & Physical Test Plans (`VERIFIED ON HOST` / `VERIFIED FROM LIVE ANDROID ADB`)
- **Objective:** Move from Stage 15A hardware reconnaissance to actionable kernel/driver/userspace integration and physical testing preparation while keeping the tablet unmodified.
- **Implementations & tests:**
  - Upgraded `rootfs/overlay/usr/local/bin/tb330fu-hwtest` to all `25` subsystems with the 9 Stage 15B-H statuses and `--level host|qemu|adb|native`; verified `--level host --json | python3 -m json.tool`.
  - Created `scripts/audit-driver-integration.py` -> all `11` priority drivers (`mtk-mmc.ko`, `musb_hdrc.ko`, `mediatek-drm.ko`, `nvt_36523n.ko`, `wlan_drv_gen4m_6768.ko`, `bt_drv_connac1x.ko`, `snd-soc-mt6768-afe.ko`, `mtk-pmic-wrap.ko`, `mt6358_battery.ko`, `mt6370-charger.ko`, `mali_kbase_mt6768_r49.ko`) passed with `bad=0`, `fw_ok=True`, matching `vermagic`.
  - Updated `scripts/build-archarm-rootfs.sh` with `/etc/systemd/network/10-usb-ncm.network` (`usb0` `192.168.7.2/24`) and `/etc/modules-load.d/tb330fu.conf` (`vendor_dlkm` modules).
  - Live ADB read-only check on `/sys/class/udc/musb-hdrc/state` (`not attached`, `current_speed=UNKNOWN`); `/sys/class/leds/lcd-backlight/*` and `/sys/class/typec/` returned `Permission denied`.
- **Files created/modified:** `scripts/audit-driver-integration.py`, `rootfs/overlay/usr/local/bin/tb330fu-hwtest`, `scripts/build-archarm-rootfs.sh`, `docs/{physical-device-test-plan.md,kernel-driver-integration.md,usb-c-physical-validation.md,native-boot-feasibility.md,stock-restoration-readiness.md,journal.md}`, `README.md`, `ROADMAP.md`.
- **Physical status:** `NOT TESTED ON PHYSICAL LINUX`; flashing remains `NO-GO` until Level 4 Windows Software Fix & official unlock eligibility are verified.

### `2026-12-14 12:32 +05:30` — Physical USB-C Cable Enumeration & `musb-hdrc` UDC Check (`VERIFIED FROM LIVE ANDROID ADB`)
- **Objective:** Verify physical USB-C cable enumeration, UDC state, speed, and Type-C port roles over USB ADB (wireless debugging off, strictly read-only).
- **Observed results (serial redacted):**
  - Host `lsusb`: `ID 17ef:7e7d Lenovo TB330FU` (`adb devices -l`: `usb:1-2`, `model:TB330FU`).
  - `/sys/class/udc/musb-hdrc/state`: `configured`, `current_speed`: `high-speed`, `maximum_speed`: `high-speed` (USB 2.0 `480 Mbps`).
  - `dumpsys usb`: `supported_modes=dual`, `current_mode=ufp`, `power_role=sink`, `data_role=device`.
- **Files changed:** Updated `docs/usb-c-physical-validation.md`, `docs/journal.md`.
- **Remaining physical gate:** `tb330fu-usb-ncm` ConfigFS binding under native Linux (`NOT TESTED ON PHYSICAL LINUX`), plus Windows **Lenovo Software Fix** & official bootloader unlock check (`NO-GO` for flashing).

### `2026-12-14 12:41 +05:30` — Read-Only `fastboot` Capability & Partition Size Verification (`VERIFIED`)
- **Objective:** With explicit user approval, reboot `TB330FU` into `lk` fastboot mode, run strictly read-only `fastboot getvar all` and `fastboot flashing get_unlock_ability`, and reboot back to Android.
- **Observed results (serial redacted):**
  - USB enumeration: `0e8d:201c MediaTek Inc. Android` (`fastboot`).
  - `version-bootloader`: `barley_row_wifi-d87cdc5-20260319103158-`.
  - `fastboot flashing get_unlock_ability`: `unlock_ability = 0` (`OKAY`, `0.005s`; OEM unlocking is OFF in Developer Options).
  - Bootloader & hardware vars: `version: 0.5`, `fuse: yes`, `hw-revision: ca00`, `battery-soc-ok: yes`, `battery-voltage: 4180mV`, `logical-block-size: 0x200`, `erase-block-size: 0x80000`, `max-download-size: 0x8000000` (`128 MiB`).
  - A/B slots: `slot-count: 2`, `current-slot: a`, `slot-retry-count:a: 1`, `slot-successful:a: yes`, `slot-successful:b: no`, `slot-unbootable:a: no`, `slot-unbootable:b: no`.
  - Exact partition sizes: `lk_a/b` `0x200000` (`2 MiB`), `boot_a/b` `0x2000000` (`32 MiB`), `vendor_boot_a/b` `0x4000000` (`64 MiB`), `init_boot_a/b` `0x800000` (`8 MiB`), `dtbo_a/b` `0x800000` (`8 MiB`), `tee_a/b` `0x600000`, `gz_b` `0x1000000`, `scp_b` `0x600000`, `spmfw_b` `0x100000`, `sspm_b` `0x100000`, `md1img_b` `0x8000000`, `nvram` `0x4000000`, `proinfo` `0x300000`, `sec1` `0x200000`, `logo` `0x800000`, `lenovoraw` `0x1000000`, `lenovocust` `0x13100000`, `super` `0x2c0000000` (`11 GiB`), `userdata` `0xb54cf8000` (~`45.32 GiB`, `f2fs`), `otp` `0x2b00000`, `flashinfo` `0x1000000`, `sgpt` `0x8000`.
  - Cleanly returned to Android via `fastboot reboot` (`OKAY`, `0.052s`).
- **Files changed:** Updated `firmware-analysis/reports/fastboot-unlock-eligibility-analysis.md`, `docs/journal.md`.

### `2026-12-14 12:51 +05:30` — Read-Only `fastboot` Unlock Eligibility Re-Check with OEM Unlocking Enabled (`VERIFIED`)
- **Objective:** Verify `sys.oem_unlock_allowed` and re-run read-only `fastboot flashing get_unlock_ability` after the user enabled OEM unlocking in Developer Options.
- **Observed results (no unlock or flash executed):**
  - ADB: `sys.oem_unlock_allowed = 1`, `ro.boot.flash.locked = 1`.
  - Fastboot: `fastboot flashing get_unlock_ability` → **`unlock_ability = 16777216`** (`0x01000000`, `OKAY`, `0.006s`), `unlocked: no`.
  - Cleanly returned to Android via `fastboot reboot` (`OKAY`, `0.051s`).
- **Files changed:** Updated `firmware-analysis/reports/fastboot-unlock-eligibility-analysis.md`, `docs/journal.md`.
- **Note:** Actual `fastboot flashing unlock` execution remains `NOT TESTED` and `BLOCKED` pending Level 4 stock recovery verification & explicit approval.

### `2026-12-14 13:01 +05:30` — Final Host Rootfs Sync & Release Artifacts Verification (`VERIFIED ON HOST`)
- **Objective:** Rebuild `build/archarm-rootfs.ext4` with the 25-subsystem `tb330fu-hwtest`, `10-usb-ncm.network`, and `modules-load.d/tb330fu.conf`, and verify all release artifacts.
- **Commands executed:** `./scripts/build-archarm-rootfs.sh && ./scripts/verify-release-artifacts.sh` (`task-2165`).
- **Observed results (`TB330FU_RELEASE_ARTIFACTS: VERIFIED`):**
  - `build/archarm-rootfs.ext4` (`2.5G`, `33,133` files, `e2fsck -fn` clean, `UUID=7b330f01-a111-4000-8000-000000000001`, `LABEL=TB330FU_ROOT`, SHA-256 `2cc494ccda0225085646000af90c63c043dd6e035e9e9773db16d53d36d34137`).
  - `build/tb330fu-boot/boot.img` (`416c59b0...`), `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`c9fb1b7c...`), `build/boot/stage1.cpio.lz4` (`abf99b3d...`), `build/tb330fu-kernel/arch/arm64/boot/Image` (`d0d372f3...`), `vmlinux.symvers` (`2db5f37a...`, `0` broken vendor imports).

### `2026-12-14 13:24 +05:30` — Stage 16 Complete: Pre-Installation Audit & Physical Device Readiness (`NO-GO` / Blockers Identified)
- **Objective:** Audit all host release artifacts (`build/release/SHA256SUMS`), rootfs config, `vendor_boot` v4 cmdline/DTB, hardware compatibility, recovery readiness, and full-replacement installation plan without modifying the tablet.
- **Key audit findings:**
  - `sha256sum -c build/release/SHA256SUMS`: all `6` artifacts `OK` (`Image` `35M`, `vmlinux.symvers` `985K`, `boot.img` `14.1 MiB`, `stage1.cpio.lz4` `1.7 MiB`, `vendor_boot-tb330fu-linux.img` `25.5 MiB`, `archarm-rootfs.ext4` `2.5 GiB`).
  - **Inconsistencies caught for pre-flash fix:**
    1. Stock DTB `chosen/bootargs` sets `root=/dev/ram`, which would cause `stage1.sh` to look for `/dev/ram` (`ERR_ROOT_NOT_FOUND`) instead of `mmcblk0p52` / `UUID=7b330f01-...`.
    2. Stock DTB `chosen/bootargs` sets `firmware_class.path=/vendor/firmware`, whereas Arch rootfs puts blobs in `/usr/lib/firmware` (needs `/vendor/firmware -> /usr/lib/firmware` symlink).
    3. `/etc/fstab` in `build/archarm-rootfs` is empty (needs `UUID=7b330f01-... / ext4 rw,noatime 0 1`).
    4. `/usr/lib/modules/.../vendor/` contains `326` unique `.ko` files (`18` overlapping names between `vendor_ramdisk00` and `vendor_dlkm` resolved to `vendor_dlkm` copies).
- **Files created/modified:** Created `docs/{stage-16-preinstallation-audit.md,hardware-compatibility-matrix.md,installation-plan.md,recovery-readiness.md}`; updated `docs/journal.md`.
- **Readiness Decision:** `HOST BUILD: COMPLETE`, `RELEASE ARTIFACTS: VERIFIED`, `KERNEL INTEGRATION: STATICALLY VERIFIED`, `BOOTLOADER READINESS: BLOCKED`, `RECOVERY READINESS: UNKNOWN (Level 1)`, `INSTALLATION PLAN: BLOCKED`, `PHYSICAL LINUX BOOT: NOT TESTED`.

### `2026-12-14 13:32 +05:30` — Stage 16 Host Pre-Installation Fixes Applied & Re-Verified (`VERIFIED ON HOST`)
- **Objective:** Resolve the 3 host-side boot/rootfs inconsistencies identified in Stage 16 (`root=/dev/ram` in DTB `chosen/bootargs`, `/vendor/firmware` path, empty `/etc/fstab`).
- **Files changed:** Modified `boot/stage1.sh`, `scripts/build-archarm-rootfs.sh`, `docs/stage-16-preinstallation-audit.md`, `docs/journal.md`.
- **Verification (`TB330FU_RELEASE_ARTIFACTS: VERIFIED` & `TEST_INITRAMFS_SUITE: VERIFIED`):**
  - `build/boot/stage1.cpio.lz4` (`7047420b...`)
  - `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`26,738,688` B, `8e039dbc...`)
  - `build/archarm-rootfs.ext4` (`2.5G`, `33,135` files, `df38c0e8...`)
  - `build/tb330fu-boot/boot.img` (`416c59b0...`), `Image` (`d0d372f3...`), `vmlinux.symvers` (`2db5f37a...`, `0` broken vendor imports).

### `2026-12-14 13:37 +05:30` — Stage 17 Bootloader Unlock Script & Preflight Validation (`VERIFIED ON HOST`)
- **Objective:** Create and validate `scripts/unlock-bootloader.sh` and `docs/stage-17-bootloader-unlock.md` without unlocking or modifying the physical tablet.
- **Files created:** `scripts/unlock-bootloader.sh`, `tests/test-unlock-script.sh`, `docs/stage-17-bootloader-unlock.md`.
- **Implementation details:**
  - Verifies `adb` and `fastboot` availability, enforces single-device connection, and verifies `TB330FU` / `barley_row_wifi` identity.
  - Checks lock state and unlock eligibility (`sys.oem_unlock_allowed=1` in ADB; `unlocked=no` and `get_unlock_ability` in Fastboot).
  - Documents `get_unlock_ability=16777216` (`0x01000000`, `1 << 24` MSB-shifted boolean) as an OEM-unlock toggle indicator rather than guaranteed Lenovo authorization (noting community reports that `fastboot flashing unlock` may still require a Lenovo-signed `sn.img` token).
  - Displays the exact command (`fastboot flashing unlock`), warns about mandatory factory reset / `userdata` erasure and Level 1 recovery readiness, requires exact `UNLOCK TB330FU` confirmation, and writes redacted preflight logs to `build/logs/unlock-preflight-*.log`.
- **Verification:**
  - `./tests/test-unlock-script.sh`: `6/6` mocked ADB/Fastboot validation tests passed (`TEST_UNLOCK_SCRIPT: VERIFIED`).
  - `./scripts/unlock-bootloader.sh --preflight-only`: live read-only ADB check against connected `TB330FU` (`barley_row_wifi`, `ro.boot.flash.locked=1`, `sys.oem_unlock_allowed=1`) passed and exited cleanly without modifying the tablet.

### `2026-12-14 13:42 +05:30` — Stage 18 Bootloader Unlock Method Analysis (`VERIFIED RESEARCH`)
- **Objective:** Identify the exact applicable bootloader unlock method for `TB330FU` (`barley_row_wifi`) on `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` without modifying the tablet or firmware.
- **Evidence inspected:**
  - Read-only `strings` inspection of `firmware/image/lk.img` (`1,319,088` B) confirmed both AOSP `flashing unlock` / `flashing get_unlock_ability` AND Lenovo token/`sn.img` verification (`ERROR: Sn Image Auth fail`, `ERROR: bootloader unlock sn check fail`, `ERROR: unlock image head check fail`, `ERROR: unlock image signature check fail`, `all token received, okay to do unlock`, `unlock_fail: verify token %d`) plus `seccfg` validation (`seccfg_ac_en`, `Major SECCFG_VALID`, `Bak SECCFG_VALID`).
  - Cross-referenced Stage 13–17 docs, `zui.com/iunlock` documentation, and TB330FU community reports (`salivo/TB-330FU`, `Grohle/de-roo-m11`, Lenovo/XDA forums).
- **Conclusion (`NO-GO` for immediate unlock; `GO` for requesting official `sn.img`):**
  - Recommended shortest valid route: request a device-specific `sn.img` from `https://www.zui.com/iunlock`, then use `fastboot flash unlock sn.img` + `fastboot oem unlock-go` (or `fastboot flashing unlock`) after backing up `userdata` and ideally verifying Windows Lenovo Software Fix recovery.
  - `mtkclient` BROM `seccfg` patching is **not recommended / blocked** (ZUI 17 A15 BROM/DA fragility, Level 1 recovery readiness, and `AI_RULES.md` §3.3).
- **Files created/updated:** `docs/stage-18-unlock-method-analysis.md`, `docs/journal.md`.

### `2026-12-14 14:17 +05:30` — Stage 19 `mtkclient` Setup & BROM Preflight (`HOST READY / AWAITING PHYSICAL BROM`)
- **Objective:** Set up `mtkclient` in an isolated Python venv on Arch Linux, verify USB/udev prerequisites, and prepare read-only BROM detection and partition backups.
- **Completed:**
  - Researched `Grohle/de-roo-m11` (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` BROM combo: power off, hold **Vol+ + Vol−**, plug USB for `0e8d:0003`; `;` with no spaces in `mtk.py multi`) and `bkerler/mtkclient` `--skipwdt` risks.
  - Cloned `bkerler/mtkclient` (`V2.1.4`) to `tools/mtkclient/` and installed CLI dependencies in `tools/mtkclient-venv/` (`Python 3.14.10`, both gitignored).
  - Created and ran [mtkclient-preflight.sh](file:///home/ross/projects/TB330FU-Linux/scripts/mtkclient-preflight.sh): `mtk.py` CLI OK, `ModemManager` inactive, `udev` `0e8d` rule missing (`/etc/udev/rules.d/52-mtk.rules` needs `sudo`), tablet currently in normal Android (`17ef:7e7d`).
- **Next:** Install `52-mtk.rules` with `sudo`, physically enter BROM (`0e8d:0003`), run `printgpt` and read-only backups to `build/mtkclient-backups/` with `sha256sum`.
- **Files created/updated:** `.gitignore`, `scripts/mtkclient-preflight.sh`, `docs/stage-19-mtkclient-brom.md`, `docs/journal.md`.

### `2026-12-14 14:24 +05:30` — Stage 19 Live `mtkclient` Detection & Watchdog Disconnect (`PARTIAL / STOPPED ON UNSTABLE LINK`)
- **Objective:** Test read-only `mtkclient printgpt` with `/etc/udev/rules.d/52-mtk.rules` installed (`CONFIGURED (0666/uaccess)`).
- **Result:**
  - `mtkclient` detected the tablet and identified `CPU: MT6768/MT6769(Helio P65/G85 k68v1)`, `HW version: 0x0`, `WDT: 0x10007000`, `Uart: 0x11002000`, `Brom payload addr: 0x100a00`, `DA payload addr: 0x201000`, `CQ_DMA addr: 0x10212000`, `Var1: 0x25`.
  - Immediately at `Preloader - Disabling Watchdog...` (`setreg_disablewatchdogtimer`), USB dropped with `USBError(5, 'Input/Output Error')` / `struct.error: unpack requires a buffer of 2 bytes`.
- **Safety action:** Stopped without running `--skipwdt` or attempting partition reads/writes on an unstable link. Documented `--skipwdt` purpose and risks in `docs/stage-19-mtkclient-brom.md`.

### `2026-12-14 14:34 +05:30` — Stage 19 Repeated `0e8d:2000` Preloader Observation (`STOPPED / SAFE`)
- **Result:** Repeated **Vol+ + Vol−** BROM attempts consistently enumerated **`0e8d:2000 MediaTek Inc. MT65xx Preloader`** instead of `0e8d:0003` (BROM), stalling at `Disabling Watchdog...` or looping on `Handshake failed`.
- **Conclusion:** BROM `0e8d:0003` is not triggered by Vol+ + Vol− on this ZUI 17.0.502 unit (or BROM is locked down in preloader). No partition reads/writes were performed; tablet remains unmodified.

### `2026-12-14 14:52 +05:30` — Stage 19 BROM Detection & Read-Only Backups (`VERIFIED`)
- **Result:** Successfully entered BROM mode (`0e8d:0003`) while `mtkclient` was listening (`HW code: 0x707`, `HW subcode: 0x8a00`, `MT6768/MT6769`, `Target config: 0xe7`), printed full GPT table, and completed read-only backups of all 13 critical partitions (`seccfg`, `proinfo`, `nvdata`, `nvram`, `persist`, `lk_a/b`, `vbmeta_a/b`, `boot_a/b`, `vendor_boot_a/b`) to `build/mtkclient-backups/`.
- **Integrity:** Verified with `sha256sum -c build/mtkclient-backups/SHA256SUMS`. Tablet remains unmodified.

### `2026-12-14 15:02 +05:30` — Stage 20 Bootloader Unlock Preparation (`VERIFIED / READY FOR APPROVAL`)
- **Verified:** `sha256sum -c build/mtkclient-backups/SHA256SUMS` (`13/13 OK`); read-only inspection of `seccfg.bin` (`8,388,608` B) confirmed `0x4D4D4D4D` (`MMMM`) `SecCfgV4` locked (`0x01`) structure, matching `mtkclient` `xflash.seccfg()` (`SecCfgV4`) and `Grohle/de-roo-m11`.
- **Documented:** Exact `mtk.py da seccfg unlock` + `mtk.py reset` sequence, `userdata` wipe, `ORANGE` state consequences, and stock-only relock/recovery requirements in `docs/stage-20-unlock-preparation.md`. No unlock or write executed.

### `2026-12-14 15:06 +05:30` — Stage 20 Bootloader Unlock Executed (`EXECUTED / AWAITING BOOT VERIFICATION`)
- **Authorization:** User explicitly authorized `mtk.py da seccfg unlock` + `mtk.py reset`.
- **Result:** `XFlashExt - Detected V4 Lockstate`, `SecCfgV4 - hwtype found: V4`, `Write: (0x200/0x200) 100.0%`, `DaHandler - Successfully wrote seccfg.`, `Reset command was sent. Disconnect usb cable to power off.`
- **Next:** Disconnect USB, power on tablet (expected `ORANGE` state warning & factory reset), and verify `ro.boot.flash.locked=0` / `fastboot getvar unlocked -> yes`.

### `2026-12-14 15:10 +05:30` — Bootloader Unlock Verified on Physical Tablet (`VERIFIED`)
- **ADB verification:**
  - `ro.boot.flash.locked = 0`
  - `ro.boot.verifiedbootstate = orange`
  - `ro.boot.vbmeta.device_state = unlocked`
- **Note:** `mtkclient` `seccfg unlock` unlocked the bootloader directly without wiping `userdata`; Orange State warning displayed at boot and Android booted normally.

### `2026-12-14 15:13 +05:30` — Stage 21 Native Deployment Plan & Artifact Audit (`READY FOR APPROVAL`)
- **Audited:** `boot.img` (`15M`, `416c59b0...`), `vendor_boot-tb330fu-linux.img` (`26M`, `8e039dbc...`), `stage1.cpio.lz4` (`1.7M`, `7047420b...`), and `archarm-rootfs.ext4` (`2.5G`) against physical `_a` slot GPT sizes (`boot_a` 32M, `vendor_boot_a` 64M, `vbmeta_a` 8M, `userdata` 45.32G).
- **Documented:** Exact `fastboot` deployment sequence (`vbmeta_a --disable-verity --disable-verification`, `boot_a`, `vendor_boot_a`, `userdata`), USB-C NCM/SSH/`tb330fu-hwtest` first-boot diagnostics, and Fastboot/BROM rollback in `docs/stage-21-deployment-plan.md`. No flashing executed.

### `2026-12-14 15:32 +05:30` — Stage 21 Pre-Flash Blockers Resolved (`VERIFIED ON HOST & QEMU`)
- **Sparse transfer (`img2simg`):** Converted `build/archarm-rootfs.ext4` (`2.5 GiB`) → `build/archarm-rootfs.simg` (`703 MiB`, `b07cf01b...`); validated `0xed26ff3a` sparse header, `98` chunks, max chunk payload `64.00 MiB <= 128 MiB` (`max-download-size`), and byte-for-byte `simg2img` round-trip (`df38c0e8...`).
- **Pre-mount `resize2fs` in `stage1`:** Added aarch64 `e2fsck`, `resize2fs`, shared libraries, and `/usr/lib -> ../lib` symlink to `scripts/pack-stage1-ramdisk.sh` and `boot/stage1.sh`; repacked `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`28,549,120` B, `baaaa143...`).
- **Verification:** `tests/test-initramfs.sh` (`4/4` including `16384 -> 65536` block QEMU auto-expansion), `tests/test-vendor-boot-v4.sh`, and `scripts/verify-release-artifacts.sh` all passed. Physical flashing remains unexecuted.

### `2026-12-14 15:44 +05:30` — First Native TB330FU-Linux Fastboot Deployment (`FLASHED / CHECKING FIRST BOOT`)
- **Pre-write verification:** `HA285WWZ` (`product: barley_row_wifi`), `unlocked: yes`, `is-userspace: no`, `current-slot: a`; all 4 image SHA-256 checksums and 13 BROM backups verified.
- **Fastboot commands executed (all `OKAY`, slot `_b`/`lk`/other partitions untouched):**
  1. `fastboot flash --disable-verity --disable-verification vbmeta_a build/mtkclient-backups/vbmeta_a.bin` → `OKAY` (`0.453s`)
  2. `fastboot flash boot_a build/tb330fu-boot/boot.img` → `OKAY` (`0.609s`)
  3. `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `OKAY` (`1.192s`)
  4. `fastboot flash userdata build/archarm-rootfs.simg` → `6/6` sparse chunks `OKAY` (`56.916s`)
  5. `fastboot reboot` → `OKAY` (`0.051s`)
- **First-boot host USB check (20s post-reboot):** No USB gadget device enumerated on `lsusb` yet; checking physical screen state.

### `2026-12-14 16:05 +05:30` — Option 1 `vendor_boot_a` Reflash (`FLASHED / CHECKING BOOT`)
- **Fix applied:** Updated `boot/stage1.sh` (`load_early_modules()`) to load `/lib/modules/modules.load` in dependency order without aborting on non-essential module failures; added QEMU `resize2fs` regression test (`16384 -> 65536` blocks) to `tests/test-initramfs.sh`.
- **Pre-flash checks (`ALL_PASS`):** `product: barley_row_wifi`, `unlocked: yes`, `is-userspace: no`, `current-slot: a`, `partition-size:vendor_boot_a: 4000000`, `vendor_boot-tb330fu-linux.img` SHA-256 `0e46236b08e1ca707e948364d96bcdb0672011757b2ace95353c3be5a45cf28c`.
- **Flash executed (`vendor_boot_a` ONLY):** `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `OKAY` (`1.209s`), `fastboot reboot` → `OKAY`.
- **Post-reboot host check (25s):** No USB device enumerated on `lsusb` yet; awaiting physical screen observation.

### `2026-12-14 16:11 +05:30` — First-Boot Hang Diagnosis (`READ-ONLY / NO FLASH`)
- **Host check:** `lsusb` / `ip link` confirm `NO_TABLET_USB_ENUMERATED` after extended wait; tablet remains on Lenovo/"Powered by Android"/unlocked-warning screen.
- **Image inspection:**
  - `vendor_boot-tb330fu-linux.img` (`VNDRBOOT` v4, `28,549,120` B) verified to contain `vendor_ramdisk00` (`7,081,946` B), `vendor_ramdisk01` (`recovery`), and `vendor_ramdisk02` (`init_boot`, `3,564,772` B) with the updated `etc/stage1.sh` (`failed_mods`, `resize2fs`), `/sbin/e2fsck`, `/sbin/resize2fs`, and DTB `bootargs` (`console=tty0 root=/dev/ram ...`).
  - `boot.img` (`ANDROID!` v4, `14,812,818` B) verified gzip-compressed (`1f8b0800...`), matching stock `boot_a.bin`.
- **Earliest blind spot / failure point:** Neither `stage1` nor early kernel brings up the DSI display (`mediatek-drm.ko` is a loadable module) or USB-C NCM (`tb330fu-usb-ncm.service` only runs after `switch_root` to `systemd`), leaving any early kernel hang or `stage1` emergency-shell fallback invisible on the `lk` splash screen.
- **Proposed next safe steps:** (1) Read-only BROM check of `userdata` / `expdb` via `mtkclient` to see whether `stage1` `resize2fs` ran, OR (2) add early USB-NCM gadget bring-up in `stage1` (`vendor_boot_a` only).

### `2026-12-14 16:17 +05:30` — Option 1 Read-Only BROM Diagnosis (`VERIFIED`)
- **BROM Read (`build/mtkclient-diag/`):**
  - `expdb.bin` (`20 MiB`, SHA-256 `f2499e7beb3fcdb268c6f8c59e254a74946b2b9ca32f4c11cf06f1fa266db2df`)
  - `userdata_1m.bin` (`1 MiB` from offset `0x30f000000`, SHA-256 `8f22eb66bf9d0a637e67c53df14ab3cd5dc6d28823a4d0dd5a26d9f9dccbbac5`)
- **Findings:**
  - `userdata_1m.bin` ext4 superblock: `TB330FU_ROOT`, `UUID=7b330f01-a111-4000-8000-000000000001`, `Block count: 655360` (`2.5 GiB`), `Mount count: 0`, `Last mount time: n/a` (`Mon Dec 14 13:30:53 2026`). **Definitively proves `stage1` `resize2fs` and `mount` never executed.**
  - `expdb.bin` contains no logs from our `28,378,987`-byte `vendor_boot` or `6.6.118` Linux panic (only earlier stock `lk` line `ramdisk @ 0x47c80000 (27583762)`).
- **Conclusion:** Failure occurs **before `userdata` mounting** — either (a) `boot_a` (`build/tb330fu-boot/boot.img`) hung/panicked before `stage1` started, or (b) `stage1` failed during module loading / storage discovery (`ERR_NO_STORAGE`) and dropped to the silent emergency shell without touching `userdata`.

### `2026-12-14 16:26 +05:30` — Option A Early USB-NCM in `stage1` (`FLASHED / NO USB ENUMERATION`)
- **Change:** Added `setup_early_usb_ncm()` (`configfs` `ncm.usb0`, `192.168.7.2:8080` BusyBox `httpd` serving `boot.log` + `dmesg.txt`) to `boot/stage1.sh`; repacked `vendor_boot-tb330fu-linux.img` (`28,549,120` B, SHA-256 `8cf64584d24d7a3d83a4a5e6d1239406d24a8a581f79f206eefa5973a8f838dc`).
- **Validation:** `TEST_INITRAMFS_SUITE`, `TEST_VENDOR_BOOT_V4_SUITE`, `TB330FU_RELEASE_ARTIFACTS: VERIFIED`.
- **Flash (`vendor_boot_a` ONLY):** `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `OKAY` (`1.132s`), `fastboot reboot` → `OKAY`.
- **Host diagnostics (25s post-reboot):** `lsusb` and `ip -br link` show **no USB gadget device enumerated**. Stopped per Option A rules without additional flashing or rollback.

### `2026-12-14 16:33 +05:30` — Stock `boot_a` Isolation Test (`EXECUTED / NO USB ENUMERATION`)
- **Pre-flash:** `product: barley_row_wifi`, `unlocked: yes`, `is-userspace: no`, `current-slot: a`, `battery-voltage: 4136mV` (`battery-soc-ok: yes`).
- **Flash (`boot_a` ONLY):** `fastboot flash boot_a build/mtkclient-backups/boot_a.bin` (`307712f0...`, `32 MiB`) → `OKAY` (`1.143s`), `fastboot reboot` → `OKAY`.
- **Host diagnostics (25s post-reboot):** `lsusb` and `ip -br link` still show **no USB gadget enumerated**.
- **Conclusion:** Proves the hang/lack of USB is **not** caused by our custom `boot.img` kernel compilation — it is inside `vendor_boot_a` (`lk` → `vendor_boot` DTB/`stage1`/USB-UDC bring-up).

### `2026-12-14 16:36 +05:30` — Option 1 Post-Stock-Boot `userdata` Superblock Check (`VERIFIED`)
- **Read-only BROM dump:** `build/mtkclient-diag/userdata_1m_post_stock_boot.bin` (`8f22eb66bf9d0a637e67c53df14ab3cd5dc6d28823a4d0dd5a26d9f9dccbbac5`) — **byte-for-byte identical** to `userdata_1m.bin`.
- **Metadata:** `TB330FU_ROOT`, `UUID=7b330f01-a111-4000-8000-000000000001`, `Block count: 655360` (`2.5 GiB`), `Mount count: 0`, `Last mount time: n/a`.
- **Conclusion:** Even with 100% stock `boot_a.bin`, `stage1` never reached `userdata` `resize2fs`/`mount` and never brought up USB-NCM. All 13 BROM backups remain intact.

### `2026-12-14 16:42 +05:30` — Minimal USB-Only `stage1` Diagnostic Prepared (`READY FOR APPROVAL / NOT FLASHED`)
- **Change (`boot/stage1.sh`):** When `USB_DIAG_ONLY=1` (default) and `/lib/modules/musb_hdrc.ko` exists, `load_early_modules()` bypasses the 151-module `modules.load` loop and loads only the verified 11-module USB-NCM dependency chain (`aee_aed.ko`, `phy-generic.ko`, `phy-mtk-tphy.ko`, `pd_dbg_info.ko`, `tcpc_class.ko`, `mm8013.ko`, `tcpc_cps8851.ko`, `tcpci_late_sync.ko`, `extcon-mtk-usb.ko`, `musb_hdrc.ko`, `musb_main.ko`) before `setup_early_usb_ncm()` (`192.168.7.2:8080` serving `boot.log` + `dmesg.txt`).
- **Artifacts & Tests (`ALL PASS`):**
  - `firmware-analysis/generated/vendor_boot-tb330fu-linux.img`: `28,549,120` B (`<= 64 MiB`), SHA-256 `06894e1045b0265fbc6f6d75bdc2d9c800301656a62859b9e39e70e985acbb42`.
  - `STAGE1_RAMDISK_VALIDATION`, `TEST_INITRAMFS_SUITE` (`4/4`), `TEST_VENDOR_BOOT_V4_SUITE`, and `TB330FU_RELEASE_ARTIFACTS: VERIFIED`.
- **What this test will establish:** Isolates whether one of the remaining ~140 non-USB modules in `modules.load` (e.g., `mrdump.ko`, `monitor_hang.ko`, `mtk_wdt.ko`) was hanging `stage1` before `setup_early_usb_ncm()`, OR whether `lk → vendor_boot` fails before `stage1` runs.
- **Safety:** All 13 BROM backups and stock `boot_a` remain untouched; stopped before flashing.

### `2026-12-14 16:45 +05:30` — Minimal USB-Only `stage1` Flash & Result (`FLASHED / NO USB ENUMERATION`)
- **Flash (`vendor_boot_a` ONLY):** `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`06894e10...`) → `OKAY` (`1.144s`), `fastboot reboot` → `OKAY`.
- **Host diagnostics (25s post-reboot):** `lsusb` and `ip -br link` still show **no USB gadget enumerated** (`192.168.7.2:8080` unreachable).
- **Significance:** Even with stock `boot_a.bin` and only the 11-module USB-NCM chain (bypassing all ~140 non-USB modules), no USB gadget enumerates. Checking `vendor_boot_a` structural diff against stock `vendor_boot_a.bin`.

### `2026-12-14 16:49 +05:30` — Option 2: 32-Module Clock/Pinctrl/PMIC/MMC/USB-NCM Chain Prepared (`READY FOR APPROVAL / NOT FLASHED`)
- **Kernel `.config` audit (`build/tb330fu-kernel/.config`):** Verified `CONFIG_USB_GADGET=y`, `CONFIG_USB_LIBCOMPOSITE=y`, `CONFIG_USB_F_NCM=y`, `CONFIG_USB_CONFIGFS=y`, `CONFIG_USB_CONFIGFS_NCM=y`, `CONFIG_CONFIGFS_FS=y`.
- **`boot/stage1.sh` update:** Updated `USB_DIAG_ONLY=1` list to the complete 32-module topological dependency closure from `modules.dep` (`aee_aed`, `clk-common`, `clk-mt6768`, `clk-mt6768-pg`, `pinctrl-mtk-v2`, `pinctrl-mt6768`, `mtk-scpsys`, `mtk-scpsys-mt6768`, `mtk-pmic-wrap`, `clkbuf`, `mrdump`, `pinctrl-mtk-common-v2_debug`, `irq-dbg`, `blocktag`, `mtk-mmc-dbg`, `ufs-mediatek-dbg`, `rpmb`, `ufs-mediatek-mod`, `mcDrvModule`, `rpmb-mtk`, `cqhci`, `mtk-mmc`, `phy-mtk-tphy`, `pd_dbg_info`, `tcpc_class`, `mm8013`, `tcpc_cps8851`, `tcpci_late_sync`, `extcon-mtk-usb`, `phy-generic`, `musb_hdrc`, `musb_main`), while keeping `mtk_wdt.ko`, `monitor_hang.ko`, and `aee_hangdet.ko` excluded.
- **Validation (`ALL PASS`):** `STAGE1_RAMDISK_VALIDATION`, `TEST_INITRAMFS_SUITE` (`4/4`), `TEST_VENDOR_BOOT_V4_SUITE`, `TB330FU_RELEASE_ARTIFACTS: VERIFIED` (`0` broken imports across 344 `.ko`).
- **Artifacts for approval:** `boot_a` = `build/tb330fu-boot/boot.img` (`416c59b0...`), `vendor_boot_a` = `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`bac87753...`). `vbmeta_a` and `userdata` untouched; all 13 BROM backups intact.

### `2026-12-14 16:54 +05:30` — Option 2 Flash (`boot_a` + `vendor_boot_a`) Result (`FLASHED / NO USB ENUMERATION`)
- **Pre-flash:** `barley_row_wifi`, `unlocked: yes`, `is-userspace: no`, `current-slot: a`.
- **Flash executed:** `boot_a` (`build/tb330fu-boot/boot.img`, `416c59b0...`) → `OKAY` (`0.575s`), `vendor_boot_a` (`firmware-analysis/generated/vendor_boot-tb330fu-linux.img`, `bac87753...`) → `OKAY` (`1.335s`), `fastboot reboot` → `OKAY`.
- **Host diagnostics (25s post-reboot):** `lsusb` and `ip -br link` still show **no USB gadget enumerated**. Stopped without further flashing.

### `2026-12-14 16:58 +05:30` — Emergency Boot-Loop Diagnosis & Stock Recovery Plan (`READ-ONLY / AWAITING APPROVAL`)
- **Symptoms:** After Option 2 (`boot_a` = `build/tb330fu-boot/boot.img`, `vendor_boot_a` = `vendor_boot-tb330fu-linux.img` with `bac87753...`), tablet entered a Lenovo-logo-to-black-screen boot loop.
- **Phase A (Fastboot read-only):** Primary bootloader Fastboot IS accessible (`HA285WWZ`, `product: barley_row_wifi`, `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `vbmeta_a=0x800000`, `boot_a=0x2000000`, `vendor_boot_a=0x4000000`).
- **Phase B (Backup verification):** `sha256sum -c build/mtkclient-backups/SHA256SUMS` passed `13/13 OK`:
  - `vbmeta_a.bin` (`8.0M`, `AVB0`, `ee7b4498...`)
  - `boot_a.bin` (`32M`, `ANDROID!`, `307712f0...`, matches `firmware/image/boot.img`)
  - `vendor_boot_a.bin` (`64M`, `VNDRBOOT`, `c6020f15...`)
- **Phase C (Recovery plan, NOT executed):** Restore `vbmeta_a`, `boot_a`, and `vendor_boot_a` on slot `_a` via Fastboot without touching slot `_b`, `lk`, `seccfg`, `nvram`, `nvdata`, or `userdata`. **Caveat:** Since `userdata` currently holds Stage 21 `archarm-rootfs` (`ext4`) instead of Android `F2FS`, Android may require a `userdata` wipe/re-init to finish booting into Android UI.

### `2026-12-14 17:05 +05:30` — Full Stock Android Recovery Executed (`FLASHED / REBOOTING`)
- **Authorization:** User explicitly approved full stock recovery (`vbmeta_a`, `boot_a`, `vendor_boot_a`, `userdata`).
- **Pre-flash:** `product: barley_row_wifi`, `unlocked: yes`, `is-userspace: no`, `current-slot: a`.
- **Fastboot commands executed (all `OKAY`, slot `_b` / `lk` / `seccfg` / `nvram` / `nvdata` untouched):**
  1. `fastboot flash vbmeta_a build/mtkclient-backups/vbmeta_a.bin` → `OKAY` (`0.321s`)
  2. `fastboot flash boot_a build/mtkclient-backups/boot_a.bin` → `OKAY` (`1.179s`)
  3. `fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin` → `OKAY` (`2.487s`)
  4. `fastboot flash userdata firmware/image/userdata.img` → `OKAY` (`0.470s`)
  5. `fastboot reboot` → `OKAY` (`0.051s`)
- **Preservation:** All 13 original BROM backups and custom TB330FU-Linux build artifacts remain intact.

### `2026-12-14 17:16 +05:30` — Stock Android 15 Boot Verified (`RECOVERED`)
- **Result:** User confirmed the `TB330FU` booted cleanly into fresh stock Android 15 and all functionality works.
- **State:** Bootloader remains unlocked (`seccfg`), all 13 original BROM backups and custom TB330FU-Linux build artifacts remain intact for future debugging.

### `2026-12-14 17:24 +05:30` — Stage 22 Reference Architecture Analysis (`VERIFIED RESEARCH`)
- **Reference repo inspected:** `https://github.com/Barley-Project/tb330fu-ubuntu` (`main` @ `684d207fbe7fc3b8a3d7c704c949055f8787daf9`, GPLv3) cloned to isolated `research/reference-tb330fu-ubuntu/` (gitignored).
- **Key architectural findings:**
  - Uses `rdinit=/tb330fu-init` in `vendor_cmdline`, strips `dvfsrc-vcore-supply`/`req-vcore` from `mmc@11230000`, sets `ldo_vdram2` `regulator-always-on`, programs `INT_POL` (`0x0c53a650`) before `i2c-mt65xx`, loads `extcon-mtk-usb` before `tcpci_late_sync` with no sleep, and uses `tb330fu_con`/`simpledrm`/`tb330fu_blklog` for display and `expdb` logging.
- **Deliverables:** Created `docs/STAGE-22-REFERENCE-ARCHITECTURE-ANALYSIS.md` and `docs/STAGE-22-NEXT-STEPS.md`; updated `.gitignore`. No production boot artifacts, firmware, or backups modified.

### `2026-12-14 17:34 +05:30` — Stage 23 P0/P1 OS Boot Fixes Applied (`VERIFIED ON HOST & QEMU / NOT FLASHED`)
- **DTB patcher (`scripts/patch-tb330fu-dtb.sh`):** Strips `dvfsrc-vcore-supply`/`req-vcore` from `/mmc@11230000` and `/mmc@11240000`, sets `regulator-always-on` on `ldo_vdram2`, and disables `/mmc@11240000` (SD).
- **Ramdisk & `vendor_cmdline` (`scripts/pack-stage1-ramdisk.sh`, `scripts/repack-vendor-boot-v4.py`):** Added `/tb330fu-init`, `--dtb` support, and `rdinit=/tb330fu-init printk.devkmsg=on log_buf_len=2m cpuidle.off=1 initcall_debug=0 ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf`.
- **`stage1` USB-OTG order (`boot/stage1.sh`):** Loads `extcon-mtk-usb.ko` before `tcpci_late_sync.ko` with no sleep + `usb_role` (`none` → `device`) fallback before binding `ncm.usb0` (`192.168.7.2:8080`).
- **Verification:** `STAGE1_RAMDISK_VALIDATION`, `TEST_INITRAMFS_SUITE` (`4/4`), `TEST_VENDOR_BOOT_V4_SUITE`, and `TB330FU_RELEASE_ARTIFACTS: VERIFIED` (`vendor_boot-tb330fu-linux.img`: `28,987,392` B, SHA-256 `19adc4363d41077a028584a187469aaa452d1f5bb7eada1fcdbfc4b4bfebaacf`). Physical tablet remains untouched on working stock Android 15.

### `2026-12-14 17:56 +05:30` — Stage 23 Conditional `vendor_boot_a` Flash (`FLASHED / NO USB ENUMERATION`)
- **Phase 1 & 2 (`ALL PASS`):** `5cf3b69`, `vendor_boot-tb330fu-linux.img` (`19adc436...`, `28,987,392` B), `13/13` backups OK, `barley_row_wifi`, `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `battery-voltage: 4113mV`.
- **Phase 3 (`vendor_boot_a` ONLY):** `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `OKAY` (`1.184s`), `fastboot reboot` → `OKAY`. `boot_a`, `vbmeta_a`, `userdata`, and slot `_b` untouched.
- **Phase 4 (25s post-reboot):** `lsusb` and `ip -br link` show **no USB gadget enumerated**. Stopped per Phase 5 rules without additional flashes or automatic rollback.

### `2026-12-14 18:05 +05:30` — `tb330fu_intpol.ko` & `tb330fu_blklog.ko` Built for `6.6.118` (`VERIFIED ON HOST / READY FOR APPROVAL`)
- **Modules built against `build/tb330fu-kernel/vmlinux.symvers` (`6.6.118-android15-8-g0393b5aebcd1-4k`):**
  - `kernel-modules/intpol/tb330fu_intpol.ko` (`INT_POL` `0x0c53a650` fix, loaded first in `stage1` with `apply=1 dump=1`)
  - `kernel-modules/blklog/tb330fu_blklog.ko` (writes persistent `kmsg` snapshots to verified all-zero `expdb` window `0x1120000..0x1200000`)
- **Validation (`ALL PASS`):** `STAGE1_RAMDISK_VALIDATION`, `TEST_INITRAMFS_SUITE` (`4/4`), `TEST_VENDOR_BOOT_V4_SUITE`, `TB330FU_RELEASE_ARTIFACTS: VERIFIED`.
  - `boot.img`: `416c59b0d32f0a2d546fd2c1ddfd84bfe053e1f4677735d5edc3ec75b014ceb4`
  - `vendor_boot-tb330fu-linux.img`: `29,208,576` B, `eb2402cf9fa6c427387c7e879b2e43e055d1b4dce1b1b541f1e5c7b5b4cd8a27`

### `2026-12-14 18:54 +05:30` — Stage 23 Boot-Loop Root-Cause Investigation (`VERIFIED / NO FLASH`)
- **Read-only Fastboot:** `HA285WWZ`, `barley_row_wifi`, `current-slot: a`, `unlocked: yes`, `is-userspace: no`, `battery-voltage: 4118mV`, `battery-soc-ok: yes`.
- **Reference projects:** Inspected `Barley-Project/tb330fu-ubuntu` (`684d207`) and `feliksyasnopolski/nevedoma-zverushka` (`118bf0b`).
- **Root cause:** Sleep test (`5a608a43...`) proved `lk → kernel → /tb330fu-init` succeeds (resetting only on ~30–60 s hardware WDT), isolating the immediate boot-loop to crashing `.ko` modules (`mrdump.ko`, `ufs-mediatek-*`, `mcDrvModule.ko`) in `load_early_modules()`.
- **Deliverables:** Created `docs/stage23-bootloop-root-cause.md` and `docs/stage23-flash-proposal.md`. No partitions modified.

### `2026-12-14 18:58 +05:30` — Stage 23 Minimal Repair Flash & Result (`vendor_boot_a` Only)
1. **Date & time:** `2026-12-14 18:58 +05:30`
2. **Phase & stage:** Stage 23 — Minimal Repair Flash (`vendor_boot_a` Only)
3. **Objective:** Remove the four crashing modules (`mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, `mcDrvModule.ko`) from `boot/stage1.sh`, add `mtk_wdt.ko`, rebuild `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`64 MiB`), flash ONLY `vendor_boot_a`, reboot, and check for USB-NCM enumeration.
4. **Exact actions performed:**
   - Updated `boot/stage1.sh` `load_early_modules()`.
   - Rebuilt `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`64 MiB`, `SHA-256: c89ca9c2e18f9d3147cba3c6dd15ba1ed78d4341ed5731af75787845d61e23d5`) and verified with `./scripts/validate-vendor-boot-v4.sh` (`VENDOR_BOOT_V4_VALIDATION: VERIFIED`).
   - Executed `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`OKAY`, `2.307s`) and `fastboot reboot` (`OKAY`, `0.056s`).
   - Waited 25 seconds and checked `lsusb`, `ip -br link`, and `ip -br addr`.
5. **Results & observed output:**
   - `lsusb`: No `0x1d6b:0x0104` / no USB-NCM gadget enumerated on host.
   - `ip -br link` / `ip -br addr`: Only `lo`, `eno1`, `wlan0`, `tailscale0` present (no `usb0`).
6. **Current project state:** `vendor_boot_a` flashed cleanly; `boot_a`, `vbmeta_a`, `userdata`, slot `_b`, `firmware/`, and `build/mtkclient-backups/` remain untouched. Awaiting user observation of the tablet screen state to decide next diagnostic step (e.g., `expdb` read via BROM if still bootlooping).

### `2026-12-14 19:13 +05:30` — Reference `stage1.sh` `vendor_boot_a` Flash & Result
1. **Date & time:** `2026-12-14 19:13 +05:30`
2. **Phase & stage:** Stage 23 — Reference `tb330fu-ubuntu` `stage1.sh` Baseline Test (`vendor_boot_a` Only)
3. **Objective:** Test `Barley-Project/tb330fu-ubuntu` `stage1.sh` + `stage1.conf` (`LABEL=TB330FU_ROOT`, `UUID=7b330f01-a111-4000-8000-000000000001`) packed onto `ZUI 17.0.502` `vendor_boot_a.bin` (`firmware-analysis/generated/vendor_boot-tb330fu-ref.img`, `64 MiB`, `SHA-256: 62426462c102e5e79bda2d8ec2cae3a406127c4684922c75e6b73c79d0867cfe`).
4. **Exact actions performed:**
   - Flashed `vendor_boot_a` (`OKAY`, `2.261s`) and rebooted.
   - Waited ~20s and checked `lsusb`, `ip -br link`, and `ip -br addr`.
5. **Results & observed output:**
   - `lsusb` / `ip -br link`: No USB-NCM gadget (`0x1d6b:0x0104` / `usb0`) enumerated on host.
6. **Current project state:** `boot_a`, `vbmeta_a`, `userdata`, slot `_b`, `firmware/`, and `build/mtkclient-backups/` remain untouched. Awaiting user observation of tablet screen state.

### `2026-12-14 19:16 +05:30` — Stock Android Recovery (`vendor_boot_a` Restored)
1. **Date & time:** `2026-12-14 19:16 +05:30`
2. **Phase & stage:** Stage 23 — Stock Android Recovery
3. **Objective:** Restore stock `vendor_boot_a` from `build/mtkclient-backups/vendor_boot_a.bin` (`SHA-256: c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8`).
4. **Exact actions performed:**
   - `fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin` (`OKAY`, `2.263s`)
   - `fastboot reboot` (`OKAY`, `0.054s`)
5. **Current project state:** Stock `vendor_boot_a` restored; `boot_a`, `vbmeta_a`, `userdata`, slot `_b`, `firmware/`, and `build/mtkclient-backups/` remain untouched.

### `2026-12-14 22:12 +05:30` — Stage 23 Reference-Based Boot Architecture Reconstruction (`HOST VERIFIED / NO FLASH`)
1. **Date & time:** `2026-12-14 22:12 +05:30`
2. **Phase & stage:** Stage 23 — Reference-Based Boot Architecture Reconstruction (Host-Side Only)
3. **Objective:** Audit `Barley-Project/tb330fu-ubuntu` (`684d207`) and `feliksyasnopolski/nevedoma-zverushka` (`118bf0b`) against `TB330FU-Linux`, identify architectural mismatches, reconstruct minimal observable `stage1` + module loading + GKI-parity QEMU testing, and verify Arch Linux ARM `systemd 262.2-1` under stock `boot-debug.img` kernel constraints without flashing the tablet.
4. **Exact actions performed:**
   - Created `docs/reference-boot-architecture-comparison.md`, `docs/stage-23-reference-architecture-reconstruction.md`, updated `docs/hardware-compatibility-matrix.md`, and created `docs/stage-23-physical-flash-proposal.md` (`1fbad5e`).
   - Created `scripts/verify-module-load-order.py` (static `loadsim` for `ZUI 17.0.502`) and `boot/modules.load.early` (`37` verified topological early modules, `LOADSIM_SUMMARY: modules=37 failures=0` with `--ignore-btf`).
   - Reconstructed `boot/stage1.sh` (removed premature Type-C/OTG loading, fixed `find_expdb_devt()` to `PARTNAME=expdb`/`mmcblk0p6` instead of `mmcblk0p44`, kept `hold_pid1` on EOF console), updated `scripts/pack-stage1-ramdisk.sh` and `scripts/validate-vendor-boot-v4.sh` (added `frag[0]+frag[2]` merged kernel CPIO unpack validation).
   - Added `--gki-parity` mode to `scripts/build-qemu-kernel.sh` (`build/qemu-gki-kernel/arch/arm64/boot/Image`, `# CONFIG_DEVTMPFS is not set`, `# CONFIG_FHANDLE is not set`, `# CONFIG_USER_NS is not set`, `# CONFIG_PID_NS is not set`, `# CONFIG_TMPFS_XATTR is not set`, `CONFIG_SECURITY_SELINUX=y`) and `tests/test-qemu-gki-parity.sh`.
5. **Verification results (`ALL HOST TESTS PASSED`, tablet untouched on stock Android):**
   - `python3 scripts/verify-module-load-order.py --ignore-btf boot/modules.load.early firmware-analysis/extracted/vendor_ramdisk00/lib/modules` → `LOADSIM_SUMMARY: modules=37 failures=0`.
   - `./tests/test-vendor-boot-v4.sh` → `TEST_VENDOR_BOOT_V4_SUITE: VERIFIED`.
   - `./scripts/validate-vendor-boot-v4.sh firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `VENDOR_BOOT_V4_VALIDATION: VERIFIED` (`SHA-256: 98474888c6910d5ed8cdffe8c7f473f7029130baef5610b82f156ef2bbfee120`, `67,108,864` B).
   - `./tests/test-initramfs.sh` → `TEST_INITRAMFS_SUITE: VERIFIED` (`4/4`).
   - `./tests/test-qemu-gki-parity.sh` (booting `vendor_ramdisk02` extracted from `vendor_boot-tb330fu-linux.img` + `build/archarm-rootfs.ext4` with `rdinit=/tb330fu-init ... lsm=bpf`) → `QEMU_GKI_PARITY_BOOT: VERIFIED` (`/dev` = `tmpfs`, `/dev/null` char device, `systemd` PID 1, `tb330fu` login, `systemd-journald`/`systemd-udevd`/`systemd-logind`/`systemd-networkd`/`sshd`/`tb330fu-devd` all `active`; only `systemd-hwdb-update.service` failed).
   - `sha256sum -c build/mtkclient-backups/SHA256SUMS` → `13/13 OK`.
6. **Current project state:** Tablet remains on recovered stock Android 15. Reconstructed minimal `boot-debug.img` + `vendor_boot-tb330fu-linux.img` architecture verified on host and ready for separate user review of `docs/stage-23-physical-flash-proposal.md`.

### `2026-12-14 22:42 +05:30` — Physical Milestone B (`steady Lenovo logo`), BROM `expdb` Read & On-Screen Boot Console Port (`HOST VERIFIED / AWAITING FLASH APPROVAL`)
1. **Date & time:** `2026-12-14 22:42 +05:30`
2. **Physical Milestone B execution (approved by user):**
   - Verified `13/13` backups (`SHA256SUMS`), `barley_row_wifi`, `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `battery-voltage: 4102mV`.
   - Flashed `vbmeta_a` (`--disable-verity --disable-verification`, `OKAY`), `boot_a` (`firmware-analysis/working-copies/boot-debug.img`, `71326ba9f7e0b5d2638558c96fb11f0b627cef8fdffa1b55ec6f1e2223552192`, `OKAY`), and `vendor_boot_a` (`firmware-analysis/generated/vendor_boot-tb330fu-linux.img`, `98474888c6910d5ed8cdffe8c7f473f7029130baef5610b82f156ef2bbfee120`, `OKAY`); `userdata` and slot `_b` untouched.
   - Observed result: tablet held steadily on the Lenovo logo (> 90 s, no bootloop), confirming `mtk_wdt` + `stage1` held PID 1 cleanly.
3. **Read-only BROM `expdb` inspection (`build/mtkclient-diag/expdb_stage23_m2.bin`, SHA-256 `09f7774ffc6719ff09132cea5f79af53f8e745c686406f6367d30f951a0aaa47`):**
   - `expdb` window `0x1120000..0x1200000` (`tb330fu_blklog`) contained `0` non-zero bytes, showing either `mtk-mmc` did not bring up `mmcblk0p6` before `load_blklog()` timed out or a module hung before `load_blklog()`.
   - Extracted exact `ZUI 17.0.502` (`4 GiB` ROW) LK display parameters from `expdb_stage23_m2.bin`: `fb_base=0x7bce0000` (`mblock` framebuffer size `0x1f20000` / `vram=32636928`), `1200x1920`, `pitch=4864` on `OVL0` layer `0` (`eBGRA8888`, panel `nt36523n_dsi_vdo_tcl_drv`), `OVL0=0x1400b000`, `OVL0_2L=0x1400c000`, `DSI0=0x14014000`, `MMSYS=0x14000000`, `MUTEX0=0x14001000`.
4. **Host-side live framebuffer console port & `stage1` observability update:**
   - Ported `kernel-modules/ovl/` (`tb330fu_ovl.c`) and `kernel-modules/console/` (`tb330fu_con.c`, `fonts.h`, `tux80.h`) for `6.6.118-android15-8-g0393b5aebcd1-4k` with `ZUI 17.0.502` verified default `fb_base=0x7bce0000UL`.
   - Updated `boot/stage1.sh` and `scripts/pack-stage1-ramdisk.sh` to load `tb330fu_ovl.ko` + `tb330fu_con.ko` early (only when `1400b000.disp_ovl0` exists), log per-module load progress and `11230000.mmc` driver/`devices_deferred` state, and strictly require `TYPE="ext4"` before touching any block device (protecting Android F2FS `userdata`).
   - Updated `docs/stage-23-physical-flash-proposal.md` for a `vendor_boot_a`-only diagnostic flash (`SHA-256: c3dcdc653609dbfa471cede8a96a8af8ec1d437ad23b1243fd9b6731a2ea42ed`, `67,108,864` B).
5. **Verification results (`ALL HOST CHECKS PASSED`):**
   - `scripts/verify-module-load-order.py /tmp/disp_seq.txt /tmp/vboot_merged_check/lib/modules` → `tb330fu_ovl.ko` (`btf=True`, `imports=22`) + `tb330fu_con.ko` (`btf=True`, `imports=44`), `LOADSIM_SUMMARY: modules=2 failures=0`.
   - `scripts/verify-module-load-order.py --ignore-btf /tmp/all_stage1_mods.txt /tmp/vboot_merged_check/lib/modules` → `LOADSIM_SUMMARY: modules=41 failures=0`.
   - `./scripts/validate-vendor-boot-v4.sh firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `VENDOR_BOOT_V4_VALIDATION: VERIFIED`.
   - `./tests/test-initramfs.sh` → `TEST_INITRAMFS_SUITE: VERIFIED` (`4/4`).
   - `./tests/test-vendor-boot-v4.sh` → `TEST_VENDOR_BOOT_V4_SUITE: VERIFIED`.
   - `./tests/test-qemu-gki-parity.sh` → `QEMU_GKI_PARITY_BOOT: VERIFIED`.
   - `sha256sum -c build/mtkclient-backups/SHA256SUMS` → `13/13 OK`.

### `2026-12-14 22:50 +05:30` — Physical `vendor_boot_a` Display Console Validation (`PASS`) & Milestone C Readiness
1. **Date & time:** `2026-12-14 22:50 +05:30`
2. **Flash executed (`vendor_boot_a` ONLY, approved):**
   - Preflight: `13/13` backups `OK`, `HA285WWZ` (`barley_row_wifi`), `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `partition-size:vendor_boot_a: 4000000`, `battery-voltage: 4133mV`.
   - `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`67,108,864` B, `c3dcdc653609dbfa471cede8a96a8af8ec1d437ad23b1243fd9b6731a2ea42ed`) → `OKAY` (`2.267s`), `fastboot reboot` → `OKAY` (`0.051s`).
3. **Physical screen observation (`IMG_20261214_224653.jpg`):**
   - `tb330fu_ovl` + `tb330fu_con` (`fb_base=0x7bce0000`, `pitch=4864`) rendered Tux + color kernel/`stage1` console at `1200x1920` cleanly (`Linux on TB330FU`, `6.6.118-android15-8-g0393b5aebcd1-4k`, `up 94.896 s`, `783 lines`).
   - Early modules (`mtk_wdt`, clocks, pinctrl, PMIC, `mtk-mmc`) bound `11230000.mmc` (`A3A561`) in `1.44 s`.
   - `stage1` reached `stage=04_HARDWARE_DISCOVERY` (`2.508s`), `stage=05_STORAGE_DISCOVERY` (`2.527s`), `stage=06_ROOT_DETECTED` (`2.527s`) on `/dev/mmcblk0p52`.
   - Because `/dev/mmcblk0p52` (`userdata`) currently holds stock Android encrypted F2FS (`unknown` to BusyBox `blkid`), the strict `TYPE="ext4"` guard refused to alter it and cleanly held PID 1 at `RECOVERY MODE: err=ERR_UNSUPPORTED_FS`.
   - Note: `tb330fu_blklog` reported `179:6` (`mmcblk0p6`, `20971520` B) starts with `00 00 00 00` instead of `ad de e0 ae` (`expdb` magic), explaining why earlier `blklog` snapshots remained empty while live display console works immediately.
4. **Conclusion & Next Milestone (Milestone C — Awaiting Explicit Approval):**
   - Kernel, `vendor_boot_a`, `stage1`, eMMC storage (`mmcblk0p52`), and live display console are **physically verified**.
   - Flashing `build/archarm-rootfs.simg` (`736,671,132` B, `SHA-256: b07cf01bc1ab9db139be68aeaadf2c3a5069e714522e2079c6ec89e8c1b5e7dc`) to `userdata` (`mmcblk0p52`) will overwrite Android user data and enable `stage1` → `e2fsck`/`resize2fs` → `switch_root` → Arch Linux ARM `systemd` PID 1.

### `2026-12-14 22:53 +05:30` — First Working Physical Prototype Snapshot Preserved (`v0.1-first-working-prototype`)
- Preserved self-contained read-only (`0444`) snapshot in `dist/first-working-prototype/` (`boot-debug.img`, `vendor_boot-tb330fu-linux.img`, `stage1.cpio.lz4`, `modules/tb330fu_{ovl,con,intpol,blklog}.ko`, `boot/{stage1.sh,modules.load.early}`, `proof_screen_20261214_224653.jpg`, `MANIFEST.txt`, `SHA256SUMS`), verified `11/11 OK`.
- Tagged local repository at `v0.1-first-working-prototype` (not pushed).
- Original `firmware/` and `build/mtkclient-backups/` (`13/13 OK`) remain completely untouched.

### `2026-12-15 00:14 +05:30` — Preserved `v0.2-arch-systemd-otg` Snapshot
- Verified Arch Linux ARM `systemd` PID 1 running cleanly on `mmcblk0p52` (`image-1797272813881.jpg`, uptime `172.432 s`, `systemd-journald`/`systemd-userdbd`/`systemd-logind`/`tb330fu-zram`/`tb330fu-usb-ncm` active; `musb-hdrc` awaiting Type-C `usb_on:1`).
- Flashed `vendor_boot_a` (`a81fddcbd72d1eb82cf5dfcef48149815f487a6ace5eedb35c054bd8be75ecca`) with staged `tb330fu-otg.service`.
- Saved read-only (`0444`) snapshot in `dist/v0.2-arch-systemd-otg/` and tagged `9e23095` as `v0.2-arch-systemd-otg` (local only).

### `2026-12-15 00:36 +05:30` — Stage 23 USB-NCM IPv4 Connectivity & SSH Reachability (`PING & TCP:22 VERIFIED`)
1. **Live host & tablet observation:**
   - Tablet enumerated on Arch host as `Bus 001 Device 114: ID 1d6b:0104` (`TB330FU USB NCM`, `cdc_ncm` → `enp0s20u2`, `UP`).
   - Root cause of missing IPv4 on host: tablet `usb0` uses static `192.168.7.2/24` (`systemd-networkd`, no DHCP server), while host `NetworkManager` had no static profile on `enp0s20u2`.
   - Added host `NetworkManager` profile `tb330fu-usb` (`192.168.7.1/24`, `ipv4.never-default yes`, `wlan0` default route preserved) → `ping -c 3 192.168.7.2` succeeded (`3/3`, `0% loss`, `2.18–3.98 ms`), `tcp 192.168.7.2:22` `OPEN`, `sshd` responded (`Permission denied (publickey,password)` because `~/.ssh/id_ed25519_tb330fu.pub` is not yet installed in `/home/tb330fu/.ssh/authorized_keys` on the running `userdata`).
2. **Repository improvements (host-side only, no tablet flash):**
   - Updated `rootfs/overlay/usr/libexec/tb330fu-usb-ncm` (deterministic `dev_addr`/`host_addr` MACs, idempotent re-bind), `rootfs/overlay/etc/systemd/network/10-usb-ncm.network` (`Name=usb*`, `IgnoreCarrierLoss=yes`), `rootfs/overlay/etc/ssh/sshd_config.d/10-tb330fu.conf` (`ListenAddress 192.168.7.2`), `rootfs/overlay/etc/systemd/system/sshd.service.d/10-usb-ncm.conf`, `scripts/build-archarm-rootfs.sh`.
   - Added `scripts/setup-host-usb-ncm.sh`, read-only `scripts/diag-usb-ncm.sh`, and `tests/test-usb-ncm.sh`.
   - Verified `./tests/test-usb-ncm.sh` → `TEST_USB_NCM_SUITE: VERIFIED`.

### `2026-12-15 00:46 +05:30` — Milestone C Verified (`v0.3-arch-ssh-usb-ncm` Snapshot)
- **Physical tablet SSH & bidirectional ping verified:** `tb330fu@tb330fu` (`usb0` `192.168.7.2/24`), `systemd-networkd`, `tb330fu-usb-ncm`, `tb330fu-otg`, and `sshd` all `active` (`28min` uptime); `ping -c 3 192.168.7.1` from tablet succeeded (`3/3`, `0%` loss, `1.91–2.77 ms` RTT); `Accepted publickey for tb330fu` confirmed.
- **Snapshot preserved:** Read-only (`0444`) archive in `dist/v0.3-arch-ssh-usb-ncm/` and local Git tag `v0.3-arch-ssh-usb-ncm` on `b5b3952` (not pushed).
- **Original backups:** `build/mtkclient-backups/SHA256SUMS` (`13/13 OK`) untouched.

### `2026-12-15 00:51 +05:30` — Stage 24 Display & Touchscreen Technical Diagnosis and Plan (`NO FLASH`)
- Inspected live tablet via SSH (`192.168.7.2`), `dtb.dts`, `boot-debug` Kconfig, and `vendor_dlkm` modules.
- Confirmed display pipeline (`nt36523n_dsi_vdo_tcl_drv`, `fb_base=0x7bce0000`, `1200x1920@90Hz`, `disp_pwm0@1100e000`) and touchscreen DT node (`/spi0@1100a000/touch@0`, `novatek,NVT-ts-spi`, `nvt_36523n.ko` + 7-module closure `56/56` `0` `loadsim` failures, firmware `novatek_ts_tcl_fw.bin` / `novatek_ts_fw.bin`).
- Created [stage-24-display-touchscreen-plan.md](file:///home/ross/projects/TB330FU-Linux/docs/stage-24-display-touchscreen-plan.md) with compatibility report and SSH-based isolated test plan (`tb330fu_fb` + `simpledrm` first, then `nvt_36523n`).

### `2026-12-15 01:04 +05:30` — Stage 25 Host Build & Validation (`tb330fu_fb.ko`, `simpledrm.ko`, `tb330fu-tty`)
- Inspected live tablet via SSH (`192.168.7.2`): confirmed `6.6.118-android15-8-g0393b5aebcd1-4k` lacks `CONFIG_VT`/`CONFIG_FB` (`/dev/tty0` absent, `getty@tty1` skipped) and verified `mblock-17-framebuffer` (`0x7bce0000`, `0x1f20000`, `no-map`) in live DT.
- Ported `kernel-modules/fb/` (`fb_base=0x7bce0000UL`) and `kernel-modules/simpledrm/` (`buf1=0x7c5c8000UL`, `buf2=0x7ceb0000UL`), built both against `build/tb330fu-kernel` (`LOADSIM_SUMMARY: modules=2 failures=0`, `btf=True`).
- Built `src/tb330fu-tty.c` (`aarch64` static KMS/DRM dumb-buffer PTY `/bin/login` terminal, `TB330FU_TTY_HEADLESS_TEST: PASS (120x37 cells)`).
- Documented diagnosis, validation, and `/tmp/` SSH test plan in [stage-25-native-tty-display.md](file:///home/ross/projects/TB330FU-Linux/docs/stage-25-native-tty-display.md). Awaiting user approval before copying to tablet.

### `2026-12-15 01:20 +05:30` — Stage 25 Physical Display, Backlight & `tb330fu-tty` Verification
- Loaded `tb330fu_fb.ko` (`e9b66171...`) and `simpledrm.ko` (`c66a9f24...`) into `/dev/shm/stage25/` over SSH: `/dev/dri/card0` (`card0-DSI-1`, `1200x1920@90`) and `/sys/class/backlight/tb330fu_bl/` created cleanly.
- Fixed two-pass `DRM_IOCTL_MODE_GETCONNECTOR` + `DRM_MODE_UNKNOWNCONNECTION` handling in `src/tb330fu-tty.c` (`688d9ba8...`), started `tb330fu-tty.service`, and confirmed **`tb330fu login:`** rendered on the physical tablet display (`PID 1409` → `PID 1413 /bin/login` on `pts/1`).
- **Physical backlight verified:** writing `900` / `200` / `494` to `/sys/class/backlight/tb330fu_bl/brightness` visibly changed tablet screen brightness.
- **USB-NCM & SSH:** remained operational across cable unplug/replug (`enp0s20u2` `192.168.7.1/24` ↔ `192.168.7.2`).
- **Pending:** Local interactive keyboard login (user's USB keyboard/adapter did not work on phone either) and Stage 25 follow-up touchscreen (`nvt_36523n.ko`) test.

### `2026-12-15 01:30 +05:30` — Stage 26 Phase A Remote Keyboard Bridge (`HOST VERIFIED / NO TABLET CHANGES`)
- Added authenticated Unix-domain socket input (`--input-sock=/run/tb330fu-tty/input.sock`, `0660 root:1000`, `SO_PEERCRED` UID `0`/`1000` check, `'K'` framed `<=250` B payloads) + child reaping to `src/tb330fu-tty.c`.
- Created `src/tb330fu-kbd-server.c` (tablet forwarder under `tb330fu`) and `src/tb330fu-kbd.c` (laptop raw-TTY SSH client with `Ctrl+]` detach).
- Verified `./tests/test-remote-kbd.sh` → `TEST_REMOTE_KBD_SUITE: VERIFIED` (headless render, `660` perms, long input, backspace, `Ctrl+C`/`Z`, malformed frame rejection, disconnect/reconnect).
- Documented in [stage-26-remote-keyboard-bridge.md](file:///home/ross/projects/TB330FU-Linux/docs/stage-26-remote-keyboard-bridge.md). Stopped before Phase B deployment awaiting approval.

### `2026-12-15 01:39 +05:30` — Fixed `OSC 3008` Shell-Integration Metadata Leak in `tb330fu-tty` (`HOST VERIFIED`)
- **Root cause:** Arch Linux ARM `systemd` (`262.2-1`) installs `/etc/profile.d/80-systemd-osc-context.sh`, which emits `OSC 3008` (`\e]3008;user=tb330fu;hostname=tb330fu;bootid=...;type=command\e\\`) on Bash prompts/commands. `term_putc()` in `src/tb330fu-tty.c` previously only parsed `ESC [` (`CSI`), dropping out of escape state on `]` and printing the `OSC` payload literally.
- **Fix (`src/tb330fu-tty.c`):** Added proper `OSC`/`DCS`/`APC`/`PM`/`SOS` (`ESC ]`/`P`/`_`/`^`/`X` terminated by `BEL` `0x07`, `ST` `ESC \\`, or `0x9c`), charset designation (`ESC (`/`)/`/`*`/`+`), `RIS` (`ESC c`), and `CHA`/`VPA`/`ECH`/`DCH`/`ICH` CSI handling.
- **Validation:** `./tests/test-remote-kbd.sh` → `TEST_REMOTE_KBD_SUITE: VERIFIED` (including `OSC 3008`, `OSC 0`, `DCS`, `ESC ( B`, and `clear` `ESC[H ESC[J`). Rebuilt `build/stage26/tb330fu-tty` (`SHA-256: f8ab87e5c6bb1660a50f4537efa44135f7abaff424ca0d98e7b9d910ab888d5b`). Stopped before tablet deployment.

### `2026-12-15 01:48 +05:30` — Preserved `v0.4-display-tty-kbd` & Added Display/TTY Persistence Units
- **Live verification:** User confirmed `OSC 3008` metadata leak is resolved and `tb330fu-tty` + `tb330fu-kbd` work cleanly on the tablet display.
- **Snapshot:** Saved read-only (`0444`) archive in `dist/v0.4-display-tty-kbd/` (`13/13 OK`) and tagged `28f659b` as `v0.4-display-tty-kbd` (local only).
- **Persistence setup (rootfs-only, zero partition flashing):**
  - Added [tb330fu-display.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-display.service) and [tb330fu-tty.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-tty.service) (`After=tb330fu-usb-ncm.service sshd.service`, kill-switch `/var/lib/tb330fu/no-display`).
  - Updated `src/tb330fu-kbd.c` default remote server to `/usr/local/bin/tb330fu-kbd-server` and created `scripts/install-display-tty.sh`, staging all files to `/dev/shm/tb330fu-persist/` on the tablet.

### `2026-12-15 19:15 +05:30` — Copilot Contribution: Terminal Renderer Repair (`src/tb330fu-tty.c`, Fonts & Terminfo)
*Attributed to **GitHub Copilot** (`copilot/.planning/2026-12-15-unicode-tty-rendering-fix/`, `2026-12-15-deploy-tablet-unicode-renderer/`).*
- **Objective:** Fix broken Unicode, UTF-8, and Nerd Font glyph rendering in the native DRM/KMS terminal (`tb330fu-tty`).
- **Root cause:** `src/tb330fu-tty.c` stored each cell as a single `uint8_t` and indexed a fixed 256-entry bitmap font (`font_ter16x32`), with no UTF-8 decoder, no Unicode character-width (`wcwidth`) or combining-mark handling, no font fallback, and static linking without FreeType/Fontconfig.
- **Implementation performed:**
  - Replaced the 256-entry bitmap font path in `src/tb330fu-tty.c` with FreeType + Fontconfig TTF rasterization into the existing DRM shadow buffer, with Unicode glyph fallback.
  - Added a streaming UTF-8 byte decoder with malformed/incomplete sequence replacement (`U+FFFD`), Unicode codepoint/combining-mark/width cell fields, and width-aware clear/insert/delete/wrapping helpers for double-width characters.
  - Added `scripts/build-tb330fu-tty.sh` (host and AArch64 cross-build), `rootfs/overlay/etc/fonts/` (monospace Fontconfig preference), and `rootfs/terminfo/` (`tb330fu` terminfo entry compiled with `tic -x`, referenced by `rootfs/overlay/etc/systemd/system/tb330fu-tty.service`).
  - Updated `scripts/build-archarm-rootfs.sh` to install FreeType/Fontconfig/DejaVu runtime dependencies and extract JetBrains Mono Nerd Font Regular/Bold TTFs + OFL license.
  - Hardened `tests/test-remote-kbd.sh` with UTF-8/malformed input, combining/double-width cells, scrolling, raster fallback, terminfo, direct Unicode PTY output, and `btop` PTY integration tests.
- **Testing & physical deployment:** Host `--unicode-test`, `--headless-test`, `tic -x`, `bash -n`, and `tests/test-remote-kbd.sh` all passed. Built `build/deploy/tb330fu-tty.aarch64` (`SHA-256: c0451b363b1e561ac611211c211f74425eb79045033ed0761dff63b852badff1`), deployed to the physical Lenovo TB330FU, and verified Unicode and Nerd Font glyphs render correctly on the tablet display.

### `2026-12-15 20:06 +05:30` — Copilot Contribution: ARM64 Rootfs Build Workflow Hardening (`scripts/build-archarm-rootfs.sh`)
*Attributed to **GitHub Copilot** (`copilot/.planning/2026-12-15-arm64-rootfs-build-workflow/`).*
- **Objective:** Make `scripts/build-archarm-rootfs.sh` safe, atomic, and architecture-verified so failed builds cannot corrupt existing rootfs/ext4 outputs.
- **Investigation performed:** Identified that the previous builder deleted `build/archarm-rootfs` before package operations, could leave a stale `build/archarm-rootfs.ext4` on early failure, ignored `systemd-sysusers` errors, and printed `VERIFIED` without ELF/identity checks.
- **Implementation performed:** Added x86_64 host guard, explicit `aarch64` config assertion, unique staged rootfs/image paths with failure cleanup traps, `aarch64-linux-gnu-readelf` ELF verification, canonical `/usr/lib/os-release` + `/etc/os-release` validation, `e2fsck`/`debugfs` image checks, atomic publication, and timestamped backup of the prior rootfs tree.
- **Files changed:** `scripts/build-archarm-rootfs.sh`.
- **Tests performed:** `bash -n`, `git diff --check`, injected-failure cleanup test, and full build (`ARCH_ARM_ROOTFS_BUILD: VERIFIED`, `build/archarm-rootfs.ext4` `SHA-256: c3acd05d2ce202bc588bc83674d659bdd852e869ccf790de38a25476108729a1`).
- **Final result & limitations:** Host-side rootfs build is reproducible and atomic; no tablet flashing was performed.

### `2026-12-15 18:21 +05:30` — Copilot Contribution: Bluetooth Hardware Enablement Investigation
*Attributed to **GitHub Copilot** (`copilot/bluetooth-investigation.md`, `copilot/.planning/2026-12-15-bluetooth-hardware-enablement/`).*
- **Objective:** Diagnose why no Bluetooth HCI controller (`hci0`) exists on the Arch Linux ARM tablet.
- **Investigation performed:** Read-only SSH inspection of the tablet, DT (`dtb.dts`), `vendor_dlkm` module dependencies, and stock Android init/services. Confirmed `btif@1100c000` (`mediatek,btif`) and firmware (`BT_FW.cfg`, `soc1_0_ram_bt_1a_1_hdr.bin`) are present, and the stock path is `BTIF -> WMT -> bt_drv_connac1x -> /dev/stpbt`.
- **Implementation performed:** Investigation only; no kernel, rootfs, firmware, or tablet changes were made.
- **Files changed:** Moved report to [bluetooth-investigation.md](file:///home/ross/projects/TB330FU-Linux/docs/bluetooth-investigation.md).
- **Tests performed:** Read-only SSH inspection (`bluetooth.service` skipped due to missing `/sys/class/bluetooth`), firmware SHA-256 comparison, and static module dependency audit.
- **Final result & remaining limitations:** Identified missing `bluetooth.ko`/`hci_uart.ko` in the kernel build/rootfs, missing `/lib/modules/<release>` payload on the live tablet, and missing WMT initialization + H4 `btattach` bridge. Blocked on verified WMT initialization sequence.

### `2026-12-16 18:10 +05:30` — Stage 28: Fixed Slow Charging via MediaTek Charger Framework & PD Modules (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `sc8989x_charger_probe` resets `ICHG` to `60 mA` (`reg 0x04 = 0x01`), waiting for `mtk-master-charger`, while `/run/tb330fu-otg/otg.sh` omitted `mtk_charger_algorithm_class.ko`, `mtk_charger_framework.ko`, `mtk_pd_adapter.ko`, `mtk_chg_type_det.ko`, and `mtk_pd_charging.ko`.
- **Fix & persistence:** Deployed the 5 modules to `/usr/local/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra/` and added/enabled [tb330fu-charger.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-charger.service) (`After=tb330fu-otg.service`).
- **Verification:** `CONSTANT_CHARGE_CURRENT` increased `60000` → `480000`/`500000` uA, `mm8013` `VBUS` updated `0` → `4967` mV, and user confirmed fast charging on the 20 W wall charger.

### `2026-12-17 21:27 +05:30` — Stage 27: Native Wi-Fi Bring-Up & Persistence (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause of `/dev/wmtWifi` `EIO`:** `tb330fu-wmt-loader` requires `COMBO_IOCTL_CONNSYS_SOC_HW_INIT` (`IOR(10)`) before `DO_MODULE_INIT`; `tb330fu-wmt-launcher` requires `SET_STP_MODE` `(2 << 4) | 3` (`0x23`) and `srh_patch`/`srh_rom_patch` firmware service; and `wlan_drv_gen4m_6768.ko` requires factory NVRAM (`"WR-BUF:NVRAM"` from `mmcblk0p17` `nvdata/APCFG/APRDEB/WIFI`) before `echo 1 > /dev/wmtWifi`.
- **Userspace:** `iwd` failed due to missing `CONFIG_CRYPTO_USER_API_HASH` (`AF_ALG`) in GKI; switched to `NetworkManager` (`nmcli`) + `wpa_supplicant` with `usb0` (`192.168.7.2`) marked `unmanaged` in `/etc/NetworkManager/conf.d/10-unmanaged-usb0.conf`.
- **Persistence:** Installed the 12 Wi-Fi `.ko` modules, `tb330fu-wmt-loader`, `tb330fu-wmt-launcher`, `tb330fu-wlan-nvram`, `/var/lib/tb330fu/nvram/WIFI`, [tb330fu-wifi.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-wifi.sh), [tb330fu-wmt-launcher.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wmt-launcher.service), and [tb330fu-wifi.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wifi.service) (`enabled`, `Before=NetworkManager.service`).

### `2026-12-17 21:34 +05:30` — Updated `tb330fu-kbd` for Wireless SSH Operation (`HOST VERIFIED`)
- Updated [tb330fu-kbd.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd.c) to accept positional `[host|user@host]`, `$TB330FU_TARGET`, or `~/.config/tb330fu-kbd.target` (falling back to `tb330fu@192.168.7.2`) with `ConnectTimeout=3`.
- Rebuilt `build/stage26/tb330fu-kbd` (`-Wall -Wextra -Werror`) and verified `./tests/test-remote-kbd.sh` (`TEST_REMOTE_KBD_SUITE: VERIFIED`).

### `2026-12-17 22:15 +05:30` — Removed USB-NCM & Migrated SSH to Wi-Fi (`VERIFIED ON PHYSICAL TABLET`)
- **Pre-removal verification:** Verified SSH over Wi-Fi (`tb330fu@10.201.155.68`) before removing USB-NCM.
- **Tablet & repository cleanup:**
  - Removed `tb330fu-usb-ncm.service`, `/usr/libexec/tb330fu-usb-ncm`, `10-usb-ncm.network`, `sshd.service.d/10-usb-ncm.conf`, `10-unmanaged-usb0.conf`, `scripts/setup-host-usb-ncm.sh`, `scripts/diag-usb-ncm.sh`, and `tests/test-usb-ncm.sh`.
  - Updated [10-tb330fu.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/ssh/sshd_config.d/10-tb330fu.conf) (removed `ListenAddress 192.168.7.2`), [tb330fu-wifi.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wifi.service), [tb330fu-wmt-launcher.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wmt-launcher.service), [tb330fu-display.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-display.service), [build-archarm-rootfs.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-archarm-rootfs.sh), [build-rootfs-base.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-rootfs-base.sh), and [install-display-tty.sh](file:///home/ross/projects/TB330FU-Linux/scripts/install-display-tty.sh).
  - Preserved all normal USB, OTG, Type-C, and charging functionality (`tb330fu-otg`, `tb330fu-charger.service`).

### `2026-12-17 22:18 +05:30` — Default `tb330fu-kbd` SSH User Updated to `max`
- Updated [tb330fu-kbd.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd.c) to default to `max@<host>` (and `max@192.168.7.2` fallback) instead of `tb330fu`, and rebuilt `build/stage26/tb330fu-kbd` (`-Wall -Wextra -Werror`).

### `2026-12-17 22:21 +05:30` — Enabled `max` (`uid=1001`, `wheel`) Access on `/run/tb330fu-tty/input.sock` (`VERIFIED ON PHYSICAL TABLET`)
- Installed `~/.ssh/id_ed25519_tb330fu` public key for `max` on the tablet and updated [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c) to `chown` `/run/tb330fu-tty/input.sock` to `root:wheel` (`998`) and accept `cred.uid == 1001` (`max`).
- Cross-built `build/deploy/tb330fu-tty.aarch64`, deployed to `/usr/local/bin/tb330fu-tty` (backup at `/usr/local/bin/tb330fu-tty.bak`), restarted `tb330fu-tty.service` (`active`), and verified `max@10.201.155.68` can access `/run/tb330fu-tty/input.sock` (`srw-rw---- 1 root wheel`).

### `2026-12-17 22:55 +05:30` — Stage 29: Native Bluetooth (`hci0`) Bring-Up & Persistence (`VERIFIED ON PHYSICAL TABLET`)
- **GKI compatibility:** Built `kernel-modules/bluetooth/bluetooth.ko` (`vermagic: 6.6.118-android15-8-g0393b5aebcd1-4k`) bundling `net/bluetooth/*.c` + `hci_ldisc.c` + `hci_h4.c` + `coredump.o`, with `noexport.h` (stripping protected `bt_*`/`hci_*` exports, `#undef CONFIG_RFKILL`, `#undef CONFIG_USER_NS`) and `device_find_child` replacing `device_find_any_child` in [hci_sysfs.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/bluetooth/hci_sysfs.c).
- **Physical verification (`10.201.155.68`):** Loaded `bluetooth.ko` + `bt_drv_connac1x.ko` (`/dev/stpbt`), extracted factory BD address `c8:05:a4:68:fd:6c` (`nvdata/APCFG/APRDEB/BT_Addr`), started `tb330fu-btd`, registered `hci0` (`MTK CONNAC #1`), powered on (`btmgmt power on`, `btmgmt le on`), and discovered real BLE devices via `btmgmt find`. (`bluetoothd` MGMT 1.22 initializes `index 0` but stalls at `reset_adv_monitors()`.)
- **Persistence:** Installed `bluetooth.ko`, `bt_drv_connac1x.ko`, `tb330fu-btd`, [tb330fu-bt.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-bt.sh), [tb330fu-btd.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-btd.service), and [tb330fu-bt.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-bt.service) (`enabled`, `After=tb330fu-wifi.service`).

### `2026-12-17 23:03 +05:30` — Fixed `bluetoothd` / `bluetoothctl` Stall on `/dev/rfkill` (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `/proc/<pid>/stack` of `bluetoothd` showed it blocked in `rfkill_fop_read` on `/dev/rfkill` (opened without `O_NONBLOCK`, `flags: 0400002`).
- **Fix:** Added [10-no-rfkill.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/bluetooth.service.d/10-no-rfkill.conf) (`InaccessiblePaths=/dev/rfkill`) for `bluetooth.service` and enabled `bluetooth.service` on the tablet.
- **Verification:** `bluetoothctl list` → `Controller C8:05:A4:68:FD:6C tb330fu [default]` (`Powered: yes`), and `bluetoothctl --timeout 4 scan on` discovered `[NEW] Device 5E:A5:68:06:22:F7`.

### `2026-12-17 23:12 +05:30` — Enabled PipeWire + WirePlumber Bluetooth A2DP Audio (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause of `a2dp-sink profile connect failed: Protocol not available`:** No PipeWire/WirePlumber A2DP endpoint was installed/registered, and WirePlumber 0.5's `monitor.bluez.seat-monitoring` prevented A2DP registration without an active graphical seat.
- **Fix:** Installed `pipewire`, `wireplumber`, `pipewire-pulse`, and `pipewire-alsa` on the tablet, enabled `loginctl enable-linger max` + user services (`pipewire`, `pipewire-pulse`, `wireplumber`), and added [10-bluez.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/wireplumber/wireplumber.conf.d/10-bluez.conf) (`monitor.bluez.seat-monitoring = disabled`, deployed to `/home/max/.config/wireplumber/wireplumber.conf.d/10-bluez.conf`).
- **Verification:** `bluetoothctl show` confirmed `Audio Source` (`0000110a`) and `Audio Sink` (`0000110b`) A2DP endpoints registered.

### `2026-12-17 23:26 +05:30` — Stage 30 Phase A: Physical Power Button Display Blanking (`VERIFIED ON PHYSICAL TABLET`)
- Configured `systemd-logind` with `HandlePowerKey=ignore` and `HandlePowerKeyLongPress=ignore` in [10-tb330fu.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/logind.conf.d/10-tb330fu.conf).
- Added [tb330fu-powerd](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/sbin/tb330fu-powerd) and [tb330fu-powerd.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-powerd.service) to load `mtk-pmic-keys.ko` (`/dev/input/event0`) + `mtk-kpd.ko` (`/dev/input/event1`) and toggle `/sys/class/backlight/tb330fu_bl/bl_power` (`4` ↔ `0`) on `KEY_POWER` press.
- Verified physically on the tablet: pressing the power button turns the display off and pressing again restores it immediately while keeping Linux, Wi-Fi, SSH, and all running processes active.

### `2026-12-17 23:34 +05:30` — Stage 30 Phase B: Suspend (`s2idle` / `deep`) Hardware Findings (`VERIFIED ON PHYSICAL TABLET`)
- **`s2idle` (`freeze`):** Entered and exited cleanly (`rtcwake -m freeze -s 8`), though active `wlan0` (`IRQ 218`) triggers immediate wakeup (`nicEventWowWakeUpReason:15`).
- **`deep` (`mem`):** With `wlan0` active, `IRQ 218` aborts suspend (`Wakeup pending. Abort CPU freeze`). With `nmcli radio wifi off`, entering `deep` suspend caused the tablet to power off / cold-boot on the next power-button press.
- **Conclusion:** Keep `tb330fu-powerd` (`8014614`) display blanking (`bl_power` `4` ↔ `0`) as the safe, reliable daily-use power-button behavior; do **not** use `deep` (`mem`) suspend on this kernel/bootloader stack.

### `2026-12-17 23:58 +05:30` — Restored USB-NCM (`192.168.7.2/24`) Alongside Wi-Fi SSH (`VERIFIED ON PHYSICAL TABLET`)
- Restored `tb330fu-usb-ncm`, `tb330fu-usb-ncm.service`, `10-usb-ncm.network`, `scripts/setup-host-usb-ncm.sh`, `scripts/diag-usb-ncm.sh`, and `tests/test-usb-ncm.sh`, plus added [10-unmanaged-usb0.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/NetworkManager/conf.d/10-unmanaged-usb0.conf) so NetworkManager leaves `usb0` to `systemd-networkd`.
- Kept `ListenAddress 192.168.7.2` removed from `10-tb330fu.conf` so `sshd` listens on **both** Wi-Fi (`10.201.155.68`) and USB-NCM (`192.168.7.2`).
- Verified on the tablet: `tb330fu-usb-ncm.service` and `sshd.service` are `active` and `enabled`, with `usb0` `192.168.7.2/24` and `wlan0` `10.201.155.68/24`.

### `2026-12-18 00:14 +05:30` — Stage 31: Native ALSA Speaker Audio Bring-Up & Persistence (`VERIFIED ON PHYSICAL TABLET`)
- **SPM stub & CRC matching:** Built [tb330fu_spmstub.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/spmstub/tb330fu_spmstub.c) against `build/tb330fu-kernel` (`6.6.118-android15-8-g0393b5aebcd1-4k`) and patched `__crc_spm_resource_req` (`0xe46632ff`), `__crc_mtk_idle_notifier_register` (`0x0d4a9230`), and `__crc_RegisterConditionEnterSuspend` (`0xd8e8ffb8`) to match `snd-soc-mt6768-afe.ko`.
- **BTCVSD discovery:** `mt6768-mt6358.ko` initially returned `-EPROBE_DEFER` (`-517`) until `mtk-btcvsd.ko` (`18050000.mtk-btcvsd-snd`) was loaded, after which `card 0: mt6768mt6358` registered cleanly (`aplay -l`, `arecord -l`).
- **Speaker routing & physical verification:** Enabled `I2S1_CH1 DL1_CH1`, `I2S1_CH2 DL1_CH2` (`MTK_SPK_I2S_1`), `Ext_Speaker_Amp`, and `aw_dev_0..3_switch` (`Enable`), and confirmed audible 440 Hz tone playback through the built-in 4× `aw883xx` speakers via `speaker-test -D plughw:0,0 -c 2 -r 48000 -t sine -f 440`.
- **Persistence:** Installed all 11 audio `.ko` modules, [tb330fu-audio.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-audio.sh), and [tb330fu-audio.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-audio.service) (`enabled`, `active`).

### `2026-12-18 00:26 +05:30` — USB-First Auto-Detection in `tb330fu-kbd` (`HOST VERIFIED`)
- Added `usb_ssh_available()` (`192.168.7.2:22` non-blocking 150 ms probe) to [tb330fu-kbd.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd.c) so `./build/stage26/tb330fu-kbd` automatically uses USB (`max@192.168.7.2`) when directly connected and falls back to Wi-Fi (`$TB330FU_TARGET` / `~/.config/tb330fu-kbd.target`) when disconnected.
- Verified with `-Wall -Wextra -Werror` and `./tests/test-remote-kbd.sh` (`TEST_REMOTE_KBD_SUITE: VERIFIED`).

### `2026-12-18 10:10 +05:30` — Stage 31b: Fixed Speaker Audio Distortion, SRAM Kernel Panic & PipeWire/UCM2 Playback (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause 1 (Distortion):** `aw_dev_0..3_rx_volume` defaulted to `0` (`0 dB` max gain/clipping on the `aw883xx` `0..1023` attenuation scale) and `I2S1_HD_Mux` defaulted to `Normal`.
- **Root cause 2 (`mpv` kernel panic):** Any playback buffer `<= 24,576` bytes (such as `mpv`'s default `100 ms` / `19,200`-byte ALSA buffer) fits in MT6768 Audio SRAM (`0x11221000`, `ioremap`'d Device memory, `using_sram 1`), which triggers a kernel alignment fault (`ESR=0x96000061`, `EC=0x25`, `DFSC=0x21`) and immediate reboot. Buffers `> 24,576` bytes automatically fall back to normal DRAM (`using_sram 0`).
- **Fix:**
  - Updated [tb330fu-audio.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-audio.sh) to disable `DL1` (`I2S1_CH1 DL1_CH1`, `I2S1_CH2 DL1_CH2`), route `DL3` (`I2S1_CH1 DL3_CH1`, `I2S1_CH2 DL3_CH2` on), set `I2S1_HD_Mux` to `Low_Jitter`, and set `aw_dev_0..3_rx_volume` to `40`.
  - Added ALSA UCM2 profile [mt6768mt6358.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/share/alsa/ucm2/mt6768mt6358/mt6768mt6358.conf) + [HiFi.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/share/alsa/ucm2/mt6768mt6358/HiFi.conf) (with `conf.d/mt6768-mt6358/` symlinks) routing `Speaker` / `Headphones` via `hw:mt6768mt6358,3` (`DL3`) and `Mic` via `hw:mt6768mt6358,4`.
  - Added WirePlumber config [51-lenovo-m11-audio.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/wireplumber/wireplumber.conf.d/51-lenovo-m11-audio.conf) enforcing `api.alsa.period-size = 4096` and `api.alsa.period-num = 4` (`65,536`-byte buffer > Audio SRAM limit) so PipeWire always uses DRAM.
- **Verification:** `wpctl inspect @DEFAULT_AUDIO_SINK@` shows `Built-in Audio Internal speakers` (`hw:mt6768mt6358,3`), plain `mpv --no-video ~/playground/test-cc-track.wav` (`AO: [pipewire] 48000Hz stereo 2ch s16`) played cleanly without distortion or reboot, and `dmesg` confirmed `size 65536` → `DL3, using_sram 0, dma_addr 0x00000000ff380000`.

### `2026-12-18 10:35 +05:30` — Fixed `tb330fu-tty` Input Latency Regression & Upgraded Cursor (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause (latency):** Commit `ddd6cdc` added FreeType rendering (`FT_Load_Glyph` + `FT_Render_Glyph`) without caching rasterized bitmaps or tracking dirty rows, so every keystroke, PTY output, and 2-second cursor blink re-rendered all ~4,440 screen cells and copied 9.2 MB rotated to `fb_map` (`tb330fu-tty` consumed `11.1%` CPU even idle).
- **Root cause (cursor):** `term_render()` drew only a 4px underline and toggled `cursor_on` on a 2-second `time(NULL)` timer without resetting on activity.
- **Fixes in [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c):**
  - Added 8-bit rasterized glyph bitmap caching in `font_get_glyph_entry()` (and cleanup in `font_destroy()`), eliminating repeated FreeType rasterization per frame.
  - Added dirty-row comparison (`prev_cells`), `term_render_rows()`, `blit_rotated_rect()`, and `DRM_IOCTL_MODE_DIRTYFB` clip-rect damage so typing and blinking only render/blit changed rows (~240 KB per row vs 9.2 MB full screen).
  - Replaced the 4px underline with a solid white block cursor (`0xffffffff`) with high-contrast black character rendering (`0xff000000`) underneath, balanced `500 ms` `CLOCK_MONOTONIC` blink (separate from `2000 ms` `kbd_scan`), immediate `cursor_on = true` reset on input/PTY/cursor movement, and `--cursor-steady` option.
- **Verification:** `./tests/test-remote-kbd.sh` (`TEST_REMOTE_KBD_SUITE: VERIFIED`), cross-compiled AArch64 binary deployed to `/usr/local/bin/tb330fu-tty` (`/usr/local/bin/tb330fu-tty.bak` preserved), idle CPU dropped from `11.1%` to `1.7%`, and user confirmed much better typing latency and cursor visibility on the tablet.

### `2026-12-18 11:03 +05:30` — Added 2000-Line Scrollback Ring Buffer to `tb330fu-tty` (`HOST VERIFIED`, `TABLET KEY TRIGGER PENDING`)
- **Diagnosis:** `struct term` in [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c) only held the visible grid (`t->cells`), `term_scroll()` discarded top rows, and `kbd_handle_event()` forwarded `KEY_PAGEUP` (`\x1b[5~`) without checking `ks->shift`.
- **Implementation:**
  - Added a bounded 2000-line ring buffer (`SCROLLBACK_MAX_LINES`, `t->scrollback`), `term_visible_row()`, and `term_scroll_view()`, keeping `view_offset` pinned when new output arrives while scrolled back.
  - Updated `term_render_rows()` and the main loop's `prev_cells` diffing to render via `term_visible_row()` and hide the live cursor when `view_offset > 0`.
  - Added `Shift + PageUp`/`PageDown` (evdev + `\x1b[5;2~`/`\x1b[6;2~` remote) and scrollback navigation (`PageUp`/`PageDown`/`Up`/`Down`/`Home`/`End`/`q`/`Esc`).
- **Verification & Remaining Limitation:** Host tests (`./tests/test-remote-kbd.sh` → `TEST_REMOTE_KBD_SUITE: VERIFIED`, including scrollback retention and pinned-viewport test in `--headless-test`) passed and the AArch64 binary was deployed to `/usr/local/bin/tb330fu-tty`; however, `Shift + PageUp` on the tablet did not trigger scrollback yet (likely host-terminal `Shift+PageUp` interception over `tb330fu-kbd` or compact-keyboard `evdev` keycode). Deferred for later inspection.

### `2026-12-18 11:39 +05:30` — Stage 32: Native Touchscreen Bring-Up (`NVT36523N` over `spi0`, `VERIFIED ON PHYSICAL TABLET`)
- **Hardware & root cause:** Tablet uses `LCM_name=nt36523n_dsi_vdo_tcl_drv` with a Novatek `NT36523N` SPI touchscreen (`spi0@1100a000`, `novatek,NVT-ts-spi`), which was unbound because `spi-mt65xx.ko`, `nvt_36523n.ko`, and their dependencies (`hq_kallsyms.ko`, `hqsys_pcba.ko`, `hqsysfs.ko`, `i2c-hid.ko`) were not deployed or loaded.
- **Implementation:**
  - Added [tb330fu-touch.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-touch.sh) and [tb330fu-touch.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-touch.service) (`enabled`, `After=tb330fu-charger.service tb330fu-display.service`) loading the 7-module closure from `/usr/lib/tb330fu/touch/`.
- **Verification:**
  - `nvt_ts_probe` matched `nt36523n_dsi_vdo_tcl_drv` (`PID=0x6084`, `fw_ver=0x09`), loaded `/vendor/firmware/novatek_ts_tcl_fw.bin`, and registered `/dev/input/event3` (`NVTCapacitiveTouchScreen`, `ID_INPUT_TOUCHSCREEN=1`, `X: 0..12000`, `Y: 0..19200`, `SLOT: 0..9`) and `/dev/input/event4` (`lenovo-stylus`).
  - Live `/dev/input/event3` capture verified touch down, smooth coordinates, and clean release (`TRACKING_ID=-1`, `BTN_TOUCH=0`), with `IRQ 27 (mtk-eint 1 Edge NVT-ts)` incrementing cleanly and surviving power-button off/on and full reboot (`active`).

### `2026-12-18 11:55 +05:30` — Stage 33: Native Backlight (`tb330fu_bl`) & Non-Root `brightnessctl` Integration (`VERIFIED ON PHYSICAL TABLET`)
- **Hardware & driver:** `simpledrm.ko` ([tb330fu_flip.inc](file:///home/ross/projects/TB330FU-Linux/kernel-modules/simpledrm/tb330fu_flip.inc)) drives MediaTek `DISP_PWM0` (`0x1100e000`) and exposes `/sys/class/backlight/tb330fu_bl` (`type=raw`, `max_brightness=1023`, `actual_brightness` via `TB_PWM_APPLIED`, `bl_power` linked to DPMS).
- **Changes:**
  - Installed `brightnessctl` (`0.5.1-3`, `aarch64`) on the tablet.
  - Added [90-tb330fu-backlight.rules](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/90-tb330fu-backlight.rules) (`ACTION=="add|change", SUBSYSTEM=="backlight"` → `chgrp video` + `chmod g+w`) and added `max` to the `video` group so non-root users and future Wayland compositors can control brightness without `sudo`/SUID.
- **Verification:** Verified as `max` across `5%` (`51`), `25%` (`256`), `50%` (`512`), `+10%` (`614`), `20%-` (`409`), `75%` (`767`), `100%` (`1023`), and `50%` (`512`) with `actual_brightness` matching every step, physical screen brightness changing smoothly without flicker, and brightness restoring cleanly after power-button display off/on.

### `2026-12-18 12:07 +05:30` — Truecolor (`24-bit RGB`), 256-Color, Reverse Video, & Alternate Screen Support in `tb330fu-tty` (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `NVIM v0.13.0` defaults `termguicolors` ON even with `TERM=tb330fu`, emitting 24-bit RGB (`ESC[38;2;R;G;Bm` / `ESC[48;2;R;G;Bm`), reverse video (`SGR 7`), and alternate screen (`?1049h`/`?1049l`). `tb330fu-tty` previously only had 16-color `uint8_t fg/bg` cells, ignored `?1049h`/`?1049l` and `SGR 7`, and misparsed `38;2;R;G;B` / `38;5;N` parameter values in `30..37`, `40..47`, `90..97`, `100..107` as random ANSI colors.
- **Changes:**
  - [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c): Upgraded `struct cell` to 32-bit `0xAARRGGBB` `fg`/`bg` + `attrs` (`ATTR_BOLD`, `ATTR_REVERSE`, `ATTR_UNDERLINE`); added 256-color (`38;5;N`/`48;5;N`) and 24-bit RGB (`38;2;R;G;B`/`48;2;R;G;B`, `;` and `:` separators), reverse video (`7`/`27`), underline (`4`/`24`), `COLORTERM=truecolor`, alternate screen (`?1049h`/`?1049l`, `?47`/`?1047`), and cursor visibility (`?25l`/`?25h`).
  - [tb330fu.src](file:///home/ross/projects/TB330FU-Linux/rootfs/terminfo/tb330fu.src) & [test-remote-kbd.sh](file:///home/ross/projects/TB330FU-Linux/tests/test-remote-kbd.sh): Updated terminfo to `colors#256`, `pairs#0x10000`, `RGB`, `rev`, `smul`/`rmul`, `smcup`/`rmcup`, `civis`/`cnorm`, and 256-color `setaf`/`setab`.
- **Verification:** `./tests/test-remote-kbd.sh` (`TEST_REMOTE_KBD_SUITE: VERIFIED`), deployed AArch64 `tb330fu-tty` + terminfo to the tablet, and confirmed Neovim & 24-bit RGB colors render properly on the physical console.

### `2026-12-18 13:43 +05:30` — System Log Forensics Fixes: SSH Config, Systemd Ordering Cycles, & Masked Failed Getty Units (`VERIFIED ON PHYSICAL TABLET`)
- **Laptop SSH access (`~/.ssh/config`):** Added `~/.ssh/config` (`0600`) for `tb330fu`, `10.201.155.68`, and `192.168.7.2` (`IdentityFile ~/.ssh/id_ed25519_tb330fu`, `IdentitiesOnly yes`); verified plain `ssh max@10.201.155.68 'id'` and `ssh tb330fu@10.201.155.68 'id'` succeed without `-i`.
- **Systemd ordering cycles fixed:**
  - Removed `After=sshd.service` and `Wants=sshd.service` from [tb330fu-wifi.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wifi.service) to break the `sshd` → `network.target` → `NetworkManager` → `tb330fu-wifi` cycle.
  - Added [tb330fu-zram.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-zram.service) without `Before=swap.target` to break the `sysinit.target` → `tb330fu-devd` → `tb330fu-zram` → `swap.target` → `tmp.mount` cycle.
- **Failed getty cleanup:** Removed `/etc/systemd/system/serial-getty@ttyAMA0.service` and masked `serial-getty@ttyAMA0.service` + `getty@tty1.service` on the tablet.
- **Verification:** `systemctl --failed` reports `0 loaded units listed.` and `systemd-analyze verify tb330fu-wifi.service tb330fu-zram.service` returned zero warnings/cycles.

### `2026-12-18 13:50 +05:30` — Stage 34: ZRAM Compressed Swap (`zsmalloc.ko` + `zram.ko`, `2 GiB lz4`, `VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `/proc/config.gz` already had `CONFIG_SWAP=y`, `CONFIG_ZSMALLOC=m`, `CONFIG_ZRAM=m`, and `CONFIG_LZ4_COMPRESS=y`, so no kernel rebuild was needed — `zsmalloc.ko` and `zram.ko` were simply missing from `/usr/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/`.
- **Build & integration:**
  - Added [build-zram.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-zram.sh) to compile `zsmalloc.ko` and `zram.ko` against `build/tb330fu-kernel/vmlinux.symvers` using Android Clang r510928 (`vermagic: 6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`).
  - Added [tb330fu-zram](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-zram) (2 GiB `lz4` zram swap at priority `100`, idempotent with `/sys/block/zram0/reset`) and updated [tb330fu-zram.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-zram.service) (`ExecStop=swapoff`, no ordering cycle).
- **Verification:** Installed modules into `/usr/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra/`, ran `depmod -a`, and restarted `tb330fu-zram.service` (`active`, `0` failed units). `free -h` shows `Swap: 2.0Gi`, `zramctl` shows `/dev/zram0 lz4 2G 8 streams [SWAP]` (`Priority: 100`), and a bounded `2.9 GiB` memory-pressure test swapped cold pages into `zram0` (`884K` → `510.5K`) with zero OOMs.

### `2026-12-18 14:02 +05:30` — Stage 35: CPUFreq (`CPU_DVFS` + `mtk_ppm_v3` + `tb330fu_ppmtemp`) & Thermal Audit (`VERIFIED ON PHYSICAL TABLET`)
- **Baseline:** `/sys/devices/system/cpu/cpufreq/` was empty (no cpufreq driver loaded; bootloader left CPUs at fixed OPP). `thermal_zone0` (`battery`, `34200`–`34400` m°C) was live; `thermal_zone1..6` were charger stubs; `cooling_device*` was empty. `emimpu`, `pmic_lbat_service`, `pmic_lvsys_notify`, and `mtk_low_battery_throttling` were already loaded.
- **Root cause & architecture:** Stock `CPU_DVFS.ko` and its MediaTek power/PPM/SSPM dependencies (`sspm_v1`, `mtk_cpuhp`, `mtk_mdpm_v1`, `mtk_dynamic_loading_throttling`, `mtk_pbm`, `mtk_battery_oc_throttling`, `mediatek_static_power`, `Upower`, `mtk_ppm_v3`) match kernel `6.6.118-android15-8-g0393b5aebcd1-4k` (`vermagic` exact match) and were simply not loaded. Stock `thermal_monitor.ko` depends on the vendor GPU DVFS stack (`mtk_gpufreq_*`, incompatible with Panfrost), so `tb330fu_ppmtemp.ko` registers `mt_ppm_thermal_get_cpu_cluster_temp_cb` (CRC `0x9ffe28b8` in `mtk_ppm_v3.ko`) to prevent `ppm_get_cpu_temp, ... not init!` dmesg spam.
- **Changes:**
  - Added [tb330fu_ppmtemp.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/ppmtemp/tb330fu_ppmtemp.c), [Makefile](file:///home/ross/projects/TB330FU-Linux/kernel-modules/ppmtemp/Makefile), and [build-ppmtemp.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-ppmtemp.sh).
  - Added [tb330fu-cpufreq.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-cpufreq.sh) (with 120s boot-survival crash-loop guard and `thermal_zone0` initial temp seed) and [tb330fu-cpufreq.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-cpufreq.service).
- **Verification:** `tb330fu-cpufreq.service` `active` (`0` failed systemd units). `policy0` (`cpu0-5`, A55: `500`–`1800 MHz`, `schedutil`) and `policy6` (`cpu6-7`, A75: `850`–`2000 MHz`, `schedutil`) use `mt-cpufreq`. Controlled 8-worker load scaled `policy0` `500000` → `1800000` kHz and `policy6` → `2000000` kHz (`tz0=34400`), recovering to `500000` / `850000` kHz within 4s after stop, with `0` `ppm_get_cpu_temp` dmesg errors.

### `2026-12-18 14:08 +05:30` — Stage 36: Battery Status & Power Supply Integration Audit (`VERIFIED ON PHYSICAL TABLET`)
- **Fuel gauge & charger:** `mm8013` (`i2c-7`, `7-0055`) exposes `/sys/class/power_supply/battery` (`type=Battery`, `present=1`, `health=Good`, `technology=Li-ion`, `charge_full=6705000` µAh, `charge_full_design=7040000` µAh, `cycle_count=312`). `sc8989x_charger` (`i2c-7`, `7-006a`) exposes `/sys/class/power_supply/charger` (`type=USB`/`USB_DCP`, `MANUFACTURER=SouthChip`), alongside `aw35615_whole`, `tcpc_cps8851`, `mtk_chg_type_det`, `mtk_pd_adapter`, `mtk_charger_framework`, and `mtk_pd_charging` (`tb330fu-charger.service`).
- **Live transitions verified:**
  - Discharging: `status=Discharging`, `capacity=85%`, `voltage_now=4228000` µV, `current_now=-469000` µA, `temp=344` (34.4 °C), `charger/online=0`.
  - Charging (USB-C adapter connected): `status=Charging`, `capacity` rose `85%` → `86%` (`charge_counter` `5984000` → `6054400` µAh), `voltage_now=4382000` µV, `current_now=+2471000` µA, `charger/online=1`, `charger/type=USB_DCP`, `charger/voltage_now=8818` mV (VBUS).
  - Disconnected: returned cleanly to `status=Discharging`, `current_now=-414000` µA, `charger/online=0`, `charger/voltage_now=0`, `time_to_empty_now=833`.
- **Conclusion:** No kernel or userspace changes required; standard `/sys/class/power_supply/{battery,charger}` interfaces work natively with real hardware fuel-gauge and charger telemetry.

### `2026-12-18 14:16 +05:30` — Stage 37: Hardware Telemetry & Power Management Forensic Audit + `tb330fu-thermalguard` (`VERIFIED ON PHYSICAL TABLET`)
- **Audit findings:**
  - **Confirmed working:** `mt-cpufreq` (`policy0` A55 `500`–`1800 MHz`, `policy6` A75 `850`–`2000 MHz`, `schedutil`), `mm8013` fuel gauge (`battery`), `sc8989x_charger` (`charger`), and `zram0` (`2 GiB lz4`, priority `100`, `vm.swappiness=60`, `vm.page-cluster=3`).
  - **High-severity gap fixed:** `tb330fu_ppmtemp`'s `cpu_temp_mc` stayed frozen at its boot-time value (`34200`), `cooling_device*` was empty, and no thermal frequency cap was active. Ported [tb330fu-thermalguard](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-thermalguard) and [tb330fu-thermalguard.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-thermalguard.service) to poll `thermal_zone0` (`battery`) every 5s, update `cpu_temp_mc` (`battery + 8 °C`), and step down `scaling_max_freq` with `1.5 °C` hysteresis (`42/45/48/52 °C`).
  - **Vendor driver unit quirks documented (left untouched):** `charger/voltage_now` (`sc8989x_charger.ko`) reports mV (`8818`) instead of µV, `battery/constant_charge_voltage` (`mm8013.ko`) reports mV (`4520`) instead of µV, and `mtk-master-charger` / `mtk-*-chg` wrapper nodes report `type=Unknown` / `temp=-1270`.
- **Verification:** `tb330fu-thermalguard.service`, `tb330fu-cpufreq.service`, `tb330fu-zram.service`, and `tb330fu-charger.service` all `active` (`0` failed systemd units); `tz0=34900` → `cpu_temp_mc=42900` updating dynamically.

### `2026-12-18 14:22 +05:30` — Stage 38: `tb330fu-thermalguard` Safety & Reliability Hardening (`VERIFIED ON PHYSICAL TABLET`)
- **Audit findings:**
  - Confirmed `/proc/config.gz` lacks `CONFIG_MTK_THERMAL`, `/proc/device-tree/thermal_ctrl@1100b000` uses vendor `mediatek,therm_ctrl`, and `thermal_monitor.ko` depends on `mtk_gpufreq_*` (incompatible with Panfrost), so `thermal_zone0` (`battery`) is the only live hardware temperature sensor. Because the battery thermistor lags SoC die heating by minutes, `tb330fu-thermalguard` provides coarse heat-soak protection only (safe for light workloads / normal CLI development, not fast SoC die spike protection).
  - Hardened [tb330fu-thermalguard](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-thermalguard): added `try/except OSError` around `scaling_max_freq` writes in `apply_level()`, added `-10.0 <= t <= 100.0` °C sanity bounds on `battery_temp_c()` to reject `-127 °C` error sentinels, and added `SIGTERM`/`SIGINT` handling to restore `hw_max` on clean stop.
- **Verification:** Host-side threshold/hysteresis state-machine test (`THERMALGUARD_LOGIC: VERIFIED`), clean `systemctl restart tb330fu-thermalguard.service` (`Deactivated successfully` → `active`, `0` failed units), `tz0=34800` → `cpu_temp_mc=42800`.

### `2026-12-18 15:09 +05:30` — Stage 39: Panfrost GPU (`Mali-G52 r1 MC2`) + Scaled Landscape `labwc` Wayland Desktop (`VERIFIED ON PHYSICAL TABLET`)
- **Panfrost GPU build & bring-up:**
  - Updated [build-panfrost.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-panfrost.sh) to build `panfrost.ko` against `build/tb330fu-kernel/vmlinux.symvers` (`vermagic: 6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`, zero dependencies).
  - Added [tb330fu-gpu.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-gpu.sh) (120s boot-survival guard, sets `simpledrm` `drm_name=mediatek` + `gpu_sync=1` once `/dev/dri/renderD128` appears) and [tb330fu-gpu.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-gpu.service).
  - Verified hardware OpenGL ES 3.1 rendering on `/dev/dri/renderD128`: `EGL 1.5`, `GL_VENDOR: Mesa`, `GL_RENDERER: Mali-G52 r1 MC2 (Panfrost)`, `GL_VERSION: OpenGL ES 3.1 Mesa 26.3.2-arch1.1`, FBO `glReadPixels` `(64, 128, 191, 255)`.
- **Wayland (`labwc`) + UPower + Tablet Scaling:**
  - Installed `labwc 0.20.3` (`wlroots-0.20.2`), `upower`, and `wlr-randr 0.5.0-1` on the tablet.
  - Added [override.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/upower.service.d/override.conf) (`PrivateUsers=no`, `RestrictNamespaces=no`) to fix `upower.service` `status=217/USER` on the GKI kernel; `upower -d` reports `82%` discharging, `4.193 V`, `34.9 °C`, `312` cycles.
  - Added [90-tb330fu-input.rules](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/90-tb330fu-input.rules) (`GROUP="input"`, `MODE="0660"`), [tb330fu-wayland.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wayland.service) (`LIBSEAT_BACKEND=noop`, `WLR_RENDERER=gles2`, `Conflicts=tb330fu-tty.service`, `ExecStopPost` restores `tb330fu-tty.service`), and [tb330fu-wayland](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/bin/tb330fu-wayland).
  - Added landscape + `1.5x` HiDPI Wayland output scaling & tablet-friendly `foot` config in [autostart](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/skel/.config/labwc/autostart) (`wlr-randr --output DSI-1 --transform 270 --scale 1.5`), [environment](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/skel/.config/labwc/environment) (`XCURSOR_SIZE=32`), [rc.xml](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/skel/.config/labwc/rc.xml) (`<touch mapToOutput="DSI-1" />`), and [foot.ini](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/skel/.config/foot/foot.ini) (`JetBrainsMono Nerd Font Mono:size=13`).
- **Verification:** `labwc` launched cleanly in `1.5x` landscape with `foot`, OTG keyboard/mouse, and touchscreen working (`115.4M` peak RAM, `10.308s` CPU over `2m14s`, zero kernel/GPU errors), and restored `tb330fu-tty.service` automatically on exit (`0` failed systemd units).

### `2026-12-18 15:34 +05:30` — Stage 40: Boot/Shutdown Audit & `tb330fu-wmt-launcher.service` Deadlock Fix (`VERIFIED ON PHYSICAL TABLET`)
- **Boot & branding audit:**
  - Confirmed the early-boot Tux logo + 3-line kernel release header comes from `tb330fu_con.ko` ([tb330fu_con.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/console/tb330fu_con.c)) inside the `vendor_boot` ramdisk; `/etc/os-release` (`TB330FU-Linux (Arch Linux ARM aarch64)`), `/etc/hostname` (`tb330fu`), and `/etc/issue` are already branded.
- **Root-cause Wi-Fi deadlock fixed:**
  - [tb330fu-wmt-launcher.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wmt-launcher.service) still had `After=sshd.service`, deadlocking with `tb330fu-wifi.service` (`CONNSYS power-on failed or timed out`) after `After=sshd.service` was removed from `tb330fu-wifi.service`. Changed to `After=local-fs.target`.
- **Boot/shutdown polish:**
  - [tb330fu-display.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-display.service): changed `After=systemd-modules-load.service sshd.service` + `Wants=sshd.service` to `After=local-fs.target systemd-modules-load.service`.
  - [tb330fu-wayland.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wayland.service): guarded `ExecStopPost` with `systemctl list-jobs --no-legend | grep -qE "shutdown|reboot|poweroff|halt"` so `tb330fu-tty.service` is never restarted during shutdown/reboot.
- **Verification:** Full reboot verified over Wi-Fi SSH (`10.201.155.68`): `tb330fu-wifi`, `tb330fu-wmt-launcher`, `tb330fu-display`, `tb330fu-tty`, `tb330fu-gpu`, `tb330fu-cpufreq`, `tb330fu-thermalguard`, `tb330fu-zram` all `active`; `systemctl --failed` = `0`; `0` ordering cycles; `Startup finished in 4.204s (kernel) + 16.700s (userspace) = 20.905s`.

### `2026-12-18 16:00 +05:30` — Stage 41: Post-Audit Low-Risk Remediation (`VERIFIED ON PHYSICAL TABLET`)
- **Idempotent Wi-Fi script:** Updated [tb330fu-wifi.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/local/libexec/tb330fu-wifi.sh) to check `/sys/class/net/wlan0` and `/run/tb330fu/prop/vendor.connsys.driver.ready` before invoking `tb330fu-wmt-loader`, preventing `-EEXIST` failures on manual restarts.
- **Unnecessary services disabled:** Disabled `systemd-networkd-wait-online.service` and `seatd.service` (`tb330fu-wayland.service` uses `LIBSEAT_BACKEND=noop` because `CONFIG_VT=n`). Preserved `systemd-networkd.service` (`enabled`/`active`) because `/etc/systemd/network/10-usb-ncm.network` manages the `usb0` (`192.168.7.2`) recovery interface.
- **MOTD cleanup:** Backed up and removed `/etc/motd` (`/etc/motd.bak`).
- **Verification:** `sudo /usr/local/libexec/tb330fu-wifi.sh` exited `0`, `systemctl --failed` = `0`, `NetworkManager`, `systemd-networkd`, `tb330fu-wifi`, and `sshd` all `active`.

### `2026-12-18 16:08 +05:30` — Stage 42: Shutdown Timeout Cap & Physical Power-Off / Cold-Boot Verification (`VERIFIED ON PHYSICAL TABLET`)
- **Change:** Added [10-tb330fu-timeouts.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system.conf.d/10-tb330fu-timeouts.conf) (`DefaultTimeoutStopSec=15s`) to prevent 90 s shutdown stalls.
- **Verification:** Verified full `sudo poweroff` (`journalctl -b -1` ended cleanly with `systemd-journald: Journal stopped`, tablet powered off completely) followed by physical power-button cold boot (`Startup finished in 3.923s (kernel) + 14.344s (userspace) = 18.267s`, `graphical.target` at `13.335s`, `0` failed systemd units, all 8 core services `active` over Wi-Fi SSH `10.201.155.68`).

### `2026-12-18 16:39 +05:30` — Stage 43: Remove Tux Boot Header from `tb330fu_con.ko` (`VERIFIED ON PHYSICAL TABLET`)
- **Change:** Updated [tb330fu_con.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/console/tb330fu_con.c) to remove `draw_text()` and the Tux bitmap + 3-line kernel release header in `render_frame()`, setting `hdr_rows = 0` so all `54` rows display full-screen scrolling kernel logs while leaving the LK Lenovo splash untouched.
- **Backup & repack:** Backed up active `vendor_boot_a` (`/dev/mmcblk0p29`) to `build/mtkclient-backups/vendor_boot_a-pre-notux.img` (`67,108,864` B, `sha256: a81fddcbd72d1eb82cf5dfcef48149815f487a6ace5eedb35c054bd8be75ecca`), replaced only `frag[2]` `lib/modules/tb330fu_con.ko` (`461af539...`), and repacked/validated `build/tb330fu-boot/vendor_boot-live-notux.img` (`29,700,096` B, `sha256: efcbd43f0c22704abbd408ea157d503e280ff11c8eaed739261df9280df75a57`).
- **Verification:** Flashed `vendor_boot_a` (`HA285WWZ`, `1.105s`, `OKAY`), rebooted cleanly: `dmesg` confirms `tb330fu_con: 160x54 cells of 12x22 px (54 text rows under a 0 row header)`, user visually confirmed Lenovo splash intact and Tux + banner gone, `0` failed systemd units, Wi-Fi/SSH/TTY and all core services `active`.

### `2026-12-18 19:45 +05:30` — Stage 44: Suppress Shutdown `printk` Interleaving via `tmpfiles.d` (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `/proc/cmdline` passes `ignore_loglevel`, keeping `/sys/module/printk/parameters/ignore_loglevel=Y` and `/proc/sys/kernel/printk=7 4 1 7`, forcing all `INFO`/`WARN`/`ERR` kernel `printk`s onto `tb330fb-1` (`504:0`) during shutdown.
- **Fix:** Deployed [10-tb330fu-printk.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/tmpfiles.d/10-tb330fu-printk.conf) (`ignore_loglevel=N`, `kernel.printk=3 4 1 3`) so Stage 1 early-boot kernel logs still scroll, then runtime/shutdown console `printk` chatter is suppressed while `dmesg` and `journald` retain all kernel logs.
- **Verification:** Tested `sudo reboot` on the physical tablet: user confirmed clean shutdown without `printk` interleaving; post-reboot `ignore_loglevel=N`, `kernel.printk=3 4 1 3`, `journalctl -k -b` (`11297` lines) and `journalctl -b -1 -k` retained, `0` failed systemd units, `wlan0` (`10.210.133.68`) and USB-NCM (`192.168.7.2`) active. *(Follow-up noted: `tb330fu_con.c` needs `CSI A` / `CSI G` / `CSI 2K` for `systemd` stop-job spinner in-place updates.)*

### `2026-12-18 20:16 +05:30` — Stage 45: `tb330fu_con` TTY Driver (`/dev/tb330fb0`), Pause/Resume Handoff, & ANSI Spinner Support (`VERIFIED ON PHYSICAL TABLET`)
- **Changes:**
  - [tb330fu_con.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/console/tb330fu_con.c): Added `tb_tty_driver` (`/dev/tb330fb0`, `tb_con_device`, `tb_tty_write` serialized under `grid_lock`), pause/resume on `MARK_REQ` (`render_lock` before `MARK_ACK`), per-cell `cellcol` + ANSI SGR parser (`0`, `1`, `22`, `31`/`32`/`33`/`36`/`37`), `CSI A` (cursor up), `CSI G` (column absolute), `CSI 0/1/2 K`, `CSI 2J`, and `\b` backspace (keeping `con_write` immune to TTY ANSI state).
  - [sd_main.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/simpledrm/sd_main.c): Replaced `static bool done` with `sdev->con_lock` + `sdev->con_taken` and added `simpledrm_lastclose()` (flips OVL0 to `buf0`, keeps backlight on, clears `MARK_ACK`/`MARK_REQ`).
  - [stage1.sh](file:///home/ross/projects/TB330FU-Linux/boot/stage1.sh): Reads `/sys/class/tty/tb330fb0/dev` (`504:0`) and sets `/dev/console` before `switch_root`.
- **Verification:** Host `TB330FU_CON_SPINNER_TEST: PASS`; repacked `build/tb330fu-boot/vendor_boot-live-spinner.img` (`29,728,768` B, `sha256: 9e549babb25cbd271509fe3fa0d3b18e56242bf4b0694de4bc26aa145f512e4f`); flashed `vendor_boot_a` (`HA285WWZ`, `1.122s`, `OKAY`); booted cleanly (`TB330FU STAGE1: TB330FU DISP: /dev/console -> 504:0 (tb330fb0)`, `DRM client took screen, console paused`, `0` failed units, `wlan0` + USB-NCM UP).

### `2026-12-18 20:36 +05:30` — Stage 46: `fakeroot-tcp` for `makepkg`/`yay` & Default Boot Brightness (`200`) (`VERIFIED ON PHYSICAL TABLET`)
- **`fakeroot-tcp` (`1.37.2-1`):** Stock Arch `fakeroot` failed with `ENOSYS` (`CONFIG_SYSVIPC` disabled in GKI kernel). Built `fakeroot` with `--with-ipc=tcp` on the tablet and packaged `fakeroot-tcp-1.37.2-1-aarch64.pkg.tar.xz` (`provides=('fakeroot=2:1.37.2')`), restoring `fakeroot` / `makepkg` / `yay` support.
- **Default boot brightness:** Updated [90-tb330fu-backlight.rules](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/90-tb330fu-backlight.rules) (`ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="tb330fu_bl", ATTR{brightness}="200"`), verified via `udevadm trigger --action=add --subsystem-match=backlight` (`brightness=200`).

### `2026-12-18 23:47 +05:30` — Stage 47: Native Hyprland Desktop (`0.57.2`) with Panfrost GPU & Landscape Touchscreen (`VERIFIED ON PHYSICAL TABLET`)
- **Packages & GPU:** Installed `hyprland 0.57.2-4` and `aquamarine 0.16.0-1` on the tablet alongside existing `mesa 1:26.3.2-1` and `libdrm 2.4.134-1`. Verified Panfrost hardware rendering (`Renderer: Mali-G52 r1 MC2 (Panfrost)` on `/dev/dri/renderD128` + `/dev/dri/card0` simpledrm).
- **Overlay files added:**
  - [tb330fu-hyprland.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-hyprland.service): `LIBSEAT_BACKEND=noop`, `AQ_DRM_DEVICES=/dev/dri/card0:/dev/dri/card1`, `After=tb330fu-display.service tb330fu-gpu.service systemd-user-sessions.service user@1001.service`, `Requires=tb330fu-display.service user@1001.service`, `Wants=tb330fu-gpu.service`, `Conflicts=tb330fu-tty.service tb330fu-wayland.service`, `WantedBy=graphical.target`, `ExecStart=/usr/bin/start-hyprland`, and `ExecStopPost` restores `tb330fu-tty.service` unless shutting down.
  - [tb330fu-hyprland](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/bin/tb330fu-hyprland): launcher wrapper (`exec sudo systemctl start tb330fu-hyprland.service`).
  - [hyprland.lua](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/skel/.config/hypr/hyprland.lua): Hyprland `0.57.2` Lua config with `DSI-1` at `1200x1920@90`, `scale = 1.5`, `transform = 3` (landscape), `terminal = "foot"`, and `input.touchdevice = { enabled = true, output = "DSI-1", transform = 3 }`.
- **Verification:** Confirmed `DSI-1` `1200x1920@90` at `scale: 1.5`, `transform: 3`, Panfrost GPU rendering, and aligned landscape touchscreen input (`nvtcapacitivetouchscreen-1`) via `hyprctl reload` (`input:touchdevice:transform = 3`, `input:touchdevice:output = DSI-1`) and physical user testing.
- **Boot-race fix (`tb330fu-gpu.sh`, `tb330fu-cpufreq.sh`):** Increased `/dev/dri/renderD128` wait in [tb330fu-gpu.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-gpu.sh) from 10 s to 30 s (because `panfrost` deferred-probed at ~24.5 s on boot, leaving `simpledrm.drm_name=simpledrm` and causing Hyprland/kitty `llvmpipe` fallback at >200% CPU), and updated [tb330fu-cpufreq.sh](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-cpufreq.sh) to wait up to 15 s for early vendor modules (e.g. `emimpu`) before `modprobe`.

### `2026-12-19 00:18 +05:30` — Stage 48: Mask `serial-getty@tb330fb0.service` to Eliminate 90 s Boot Delay (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `systemd-getty-generator` generated `serial-getty@tb330fb0.service` (`BindsTo=dev-tb330fb0.device`), which timed out after 90 s because `/devices/virtual/tty/tb330fb0` (`504:0`) lacks `TAGS=:systemd:` in udev.
- **Fix:** Masked `serial-getty@tb330fb0.service` (`-> /dev/null`) on the tablet and in [serial-getty@tb330fb0.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/serial-getty@tb330fb0.service).
- **Verification:** `systemd-analyze` dropped from `3.917s (kernel) + 1min 31.955s (userspace) = 1min 35.873s` to `4.355s (kernel) + 16.937s (userspace) = 21.292s` (`graphical.target` at `16.932s`, `0` failed units, `tb330fb-1` `504:0` intact, `tb330fu-hyprland`/`tb330fu-gpu`/`tb330fu-cpufreq`/`wlan0`/`usb0` all active).

### `2026-12-19 01:09 +05:30` — Stage 49: Pull `bluetooth.service` from `tb330fu-bt.service`
- **Root cause:** `tb330fu-bt.service` ordered `Before=bluetooth.service` and brought up `hci0`, but `bluetooth.target` was not in `multi-user.target` so `bluetooth.service` (`bluetoothd`) was never queued on boot.
- **Fix:** Added `bluetooth.service` to `Wants=` in [tb330fu-bt.service](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-bt.service) (`Wants=tb330fu-wifi.service bluetooth.service`), ensuring `bluetoothd` starts right after `hci0` is ready.

### `2026-12-19 10:18 +05:30` — Stage 50: Toggle-Based Laptop/Tablet Software KVM (`tb330fu-kvm` + `tb330fu-uinput-server`)
- **Implementation:**
  - [tb330fu-kvm.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kvm.c) (`x86_64`, installed to `~/.local/bin/tb330fu-kvm`): Auto-discovers physical keyboards (`/dev/input/event*`), toggles between `LAPTOP` (ungrabbed) and `TABLET` (`EVIOCGRAB`) on `Ctrl+Alt+Space` (configurable via `--hotkey=`), waits for chord release before grabbing/ungrabbing so modifiers never stick, and forwards `8`-byte `EV_KEY` frames over `ssh -T` (preferring USB-NCM `192.168.7.2`, falling back to Wi-Fi).
  - [tb330fu-uinput-server.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-uinput-server.c) (`aarch64`): Validates `8`-byte frames, injects `EV_KEY` + `SYN_REPORT` into `/dev/uinput` (`TB330FU Virtual Keyboard`), and releases all held keys on `'R'`, `EOF`, or signal.
  - [99-tb330fu-uinput.rules](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/99-tb330fu-uinput.rules): Grants `0660 root:input` on `/dev/uinput` so `max` runs the server unprivileged over SSH.
- **Preserved:** Existing [tb330fu-kbd.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd.c) and [tb330fu-kbd-server.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-kbd-server.c) remain untouched.

### `2026-12-19 12:54 +05:30` — Stage 51: Bidirectional Wayland Clipboard Sync (`tb330fu-clip-sync`)
- **Added:** [tb330fu-clip-sync](file:///home/ross/projects/TB330FU-Linux/scripts/tb330fu-clip-sync) (installed to `~/.local/bin/tb330fu-clip-sync`), using `wl-paste --watch` + `wl-copy` on both laptop and tablet over a multiplexed SSH `ControlMaster` connection (USB-NCM `192.168.7.2` preferred, Wi-Fi fallback) with SHA-256 deduplication to prevent echo loops.

### `2026-12-19 13:54 +05:30` — Stage 52: Built-in Microphone Enablement & `/dev/snd` Permissions (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:** `tb330fu-devd` ([generated_ueventd_policy.c](file:///home/ross/projects/TB330FU-Linux/src/devd/generated_ueventd_policy.c#L28)) set `/dev/snd/*` to `tb330fu:1041`, hiding `mt6768-mt6358` from `max` and PipeWire (`audio` GID `995`); additionally `PGA1`/`PGA2` defaulted to `0` (`0 dB`) and [51-lenovo-m11-audio.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/wireplumber/wireplumber.conf.d/51-lenovo-m11-audio.conf) lacked the `Audio/Source` DRAM period-size guard (`>= 4096` frames).
- **Capture verification:** With `/dev/snd` set to `audio` and `PGA1`/`PGA2 = 3` on `AIN0` (`hw:mt6768mt6358,4`), `arecord` captured genuine analog microphone audio (`L_rms=292.7, L_peak=7067`, `R_rms=254.3, R_peak=7448`, `88k+` non-zero samples/2s).
- **Fixes:** Added [99-tb330fu-snd.rules](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/99-tb330fu-snd.rules) (`SUBSYSTEM=="sound", GROUP="audio", MODE="0660"`), added `PGA1`/`PGA2 = 3` to [HiFi.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/share/alsa/ucm2/mt6768mt6358/HiFi.conf), and added the `Audio/Source` (`alsa.device = "4"`) `period-size = 4096, period-num = 4` rule to [51-lenovo-m11-audio.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/wireplumber/wireplumber.conf.d/51-lenovo-m11-audio.conf).

### `2026-12-19 14:35 +05:30` — Stage 53: Fix `simpledrm` DPMS `atomic_disable` Wiping `MARK_REQ`/`MARK_ACK`
- **Root cause:** `simpledrm_primary_plane_helper_atomic_disable()` in [sd_main.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/simpledrm/sd_main.c#L931) unconditionally `memset` `sdev->screen_base` (`buf0`), zeroing `MARK_REQ` (`4*1210`) and `MARK_ACK` (`4*1211`) during Hyprland DPMS off and causing `tb330fu_con` to resume and race with Hyprland.
- **Fix:** Updated `simpledrm_primary_plane_helper_atomic_disable()` to only clear `buf1..N-1` via `tb330fu_flip_clear()` when `tb330fu_flip_ok` is true (preserving `buf0` `MARK_REQ`/`MARK_ACK` on DPMS off/on), and rebuilt `simpledrm.ko` (`sha256: 791f9c65e43cf7a4da68086900ad0454210e898b26c10d95caf8350aa832771d`) against `vmlinux.symvers`.

### `2026-12-27 17:41 UTC` — Stage 54: Suspend/Resume (`s2idle`) Root-Cause Diagnosis & `tb330fu_wdt_pm` Fix (`VERIFIED ON PHYSICAL TABLET`)
- **Root cause:**
  1. **Missing `MTK_INTERNAL_SPM.ko` on `deep` sleep:** `/sys/power/mem_sleep` defaulted to `s2idle [deep]`, while `tb330fu_spmstub.ko` is loaded instead of `MTK_INTERNAL_SPM.ko`. Without `MTK_INTERNAL_SPM.ko` overriding `suspend_set_ops(&slp_suspend_ops)`, `psci_suspend_ops` (`PSCI_SYSTEM_SUSPEND`) runs with uninitialized SPM/wakeup sources, and `DISP` power-down would also break `simpledrm` / `tb330fu_ovl`.
  2. **31s hardware watchdog reset during any suspend:** `nm` and `readelf -r .rela.data` on stock `vendor_ramdisk00/lib/modules/mtk_wdt.ko` proved `mtk_wdt_driver` has `.pm = NULL` (no `mtk_wdt_suspend` / `mtk_wdt_resume`). Once suspend freezes `[wdtk]`, `10007000.toprgu` (`timeout=31 sec`) expires and hard-resets the SoC; confirmed via `/proc/aed/reboot-reason` (`WDT status: 2 fiq step: 71  exception type: 2`).
- **Fixes:**
  - Added [tb330fu_wdt_pm.c](file:///home/max/projects/TB330FU-Linux/kernel-modules/wdt_pm/tb330fu_wdt_pm.c) & [Makefile](file:///home/max/projects/TB330FU-Linux/kernel-modules/wdt_pm/Makefile), and built [tb330fu_wdt_pm.ko](file:///home/max/projects/TB330FU-Linux/kernel-modules/wdt_pm/tb330fu_wdt_pm.ko) against `build/tb330fu-kernel/` (`vermagic: 6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`). Uses `register_syscore_ops()` to clear `WDT_MODE_EN` (with `WDT_MODE_KEY`) on suspend and reload/re-enable `10007000.toprgu` on resume.
  - Added [10-tb330fu.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/sleep.conf.d/10-tb330fu.conf) (`MemorySleepMode=s2idle`).
  - Added [tb330fu-wdt-pm.service](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-wdt-pm.service) to load `/usr/local/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra/tb330fu_wdt_pm.ko` on boot.
- **Verification:** `pm_test=devices` (`freeze`) passed cleanly; `rtcwake -m freeze -s 10` woke cleanly; `sudo systemctl suspend` slept and woke via the power button with Hyprland, display, touchscreen, and Wi-Fi/SSH intact (`/sys/power/suspend_stats/success = 3`, `fail = 0`); `tb330fu-wdt-pm.service` is `enabled` and `active`.

### `2026-12-30 10:04 +05:30` — Stage 55: Power-Button Suspend Sync & Bluetooth L2CAP Keyboard+Mouse Bridge (`VERIFIED ON PHYSICAL TABLET`)
- **Power-button suspend/wake fix ([tb330fu-powerd](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/usr/local/sbin/tb330fu-powerd)):**
  - `systemctl suspend` returns asynchronously as soon as `systemd-logind` queues the job, which previously caused `set_display(True)` and `drain_input()` to run before `s2idle` entry and re-suspend on the wake-up `KEY_POWER` press.
  - Updated `tb330fu-powerd` to trigger on `KEY_POWER` press (`value == 1`), call `wait_for_release(fd)` before locking/DPMS off, wait for `/sys/power/suspend_stats/success` + `fail` to increment after `systemctl suspend` (confirming `PM: suspend exit`), and then restore DPMS + drain `fd` with a `2.0 s` debounce.
- **Mouse forwarding & `SOCK_SEQPACKET` framing ([tb330fu-uinput-server.c](file:///home/max/projects/TB330FU-Linux/src/tb330fu-uinput-server.c)):**
  - Added `EV_REL` (`REL_X`, `REL_Y`, `REL_WHEEL`, `REL_HWHEEL`, hi-res wheel) and mouse buttons (`BTN_LEFT`..`BTN_TASK`) to `setup_uinput()`.
  - Replaced the single-frame `8`-byte `read()` with a `4096`-byte packet/stream loop (preventing `SOCK_SEQPACKET` truncation of multi-event packets) and batched `SYN_REPORT` per `EV_REL` chunk.
- **Bluetooth-only L2CAP input bridge ([tb330fu-bt-uinput](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/usr/local/bin/tb330fu-bt-uinput), [tb330fu-bt-uinput.service](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tb330fu-bt-uinput.service)):**
  - Paired & trusted tablet (`C8:05:A4:68:FD:6C`) and `server` (`74:40:BB:58:5E:BE`); tablet connects over L2CAP `SOCK_SEQPACKET` PSM `0x1011` to `server` (`tb330fu-kbd-bridge.py --bt-addr C8:05:A4:68:FD:6C --bt-only` with `EV_REL` coalescing), forwarding keyboard and mouse without Wi-Fi.

### `2026-12-30 12:15 +05:30` — Stage 56a: Full Tablet System Audit (Pre-Fix Baseline)
- **Faults & Errors:**
  - `xdg-document-portal.service` (user) failed (`status=6`): `/dev/fuse` is `0600` (`root:root`) instead of `0666`, blocking non-root FUSE mounts.
  - `wireplumber` logs ALSA UCM errors (`hw:0,30` 255 channels > 128 max; failed to enable UCM device `Mic`).
  - `systemd-modules-load` fails to find `crypto_user` and `pkcs8_key_parser`; `systemd[1]` fails to find `autofs4`; `bpf-restrict-fs` and `udev` ACLs fail with `Operation not supported`; `systemd-gpt-auto-generator` exits with status `1`.
- **Kernel & Driver Log Spam:**
  - `sc8989x_primary_chg` dumps 21 registers at `err` priority every 20 s (`sc8989x_dump_register`); `Awinic` (`3-0034`–`3-0037`) logs `cali_re:0 out of range`; `wlan`/`wmt` (`wmt_lib_ps_handler`, `asicFillCmdTxdInfo`, `statsParseDNSInfo`) flood `dmesg`/`journald` (`126.8M` journal usage).
- **Security & Permissions:**
  - `/etc/systemd/system/tb330fu-touch.service`, `/usr/local/libexec/tb330fu-touch.sh`, and `/usr/local/libexec/tb330fu-audio.sh` (`0644`) are owned by `tb330fu:tb330fu` instead of `root:root`.
- **Service Overlap & Junk:**
  - Both `NetworkManager` and `systemd-networkd` enabled (`networkctl` shows `Online state: offline`); `tb330fu-firstboot.service` still enabled; unused `tb330fu-tty.service` / `tb330fu-wayland.service` present.
  - 13 `.bak` / `~` backup files across `/etc`, `/usr/local`, `/usr/libexec`, and `/home/max`; 3 orphan Pacman packages (`cargo-auditable`, `check`, `po4a`); `1.8G` in `/var/cache/pacman/pkg` and `1.9G` in `/home/max/.cache`.

### `2026-12-30 12:18 +05:30` — Stage 56b: System Cleanup & Overlay Remediation (`VERIFIED ON PHYSICAL TABLET`)
- **User-level cleanup applied:**
  - Removed `/home/max/.zshrc.bak` and cleared `~/.cache/{yay,go-build,pip}`.
- **Rootfs overlay fixes added:**
  - [99-tb330fu-fuse.rules](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/udev/rules.d/99-tb330fu-fuse.rules): sets `/dev/fuse` mode to `0666` so `xdg-document-portal.service` can open FUSE.
- **Root-level remediation executed ([fix-tablet-audit.sh](file:///home/max/projects/TB330FU-Linux/scripts/fix-tablet-audit.sh)):**
  - Fixed `root:root` ownership on `tb330fu-touch.service` (`0644`), `tb330fu-touch.sh` (`0755`), and `tb330fu-audio.sh` (`0755`), applied `/dev/fuse` `0666` + udev rule, masked `systemd-gpt-auto-generator`, disabled `tb330fu-firstboot.service`, removed 12 root-owned `.bak`/`~` files, removed 11 orphan/unused packages (`532.19 MiB`), cleaned `/var/cache/pacman/pkg`, and vacuumed `journald` (`92.9M` freed -> `30.6M` total). Note: `/etc/modules-load.d` is intentionally mounted as a read-only `tmpfs` by [stage1.sh](file:///home/max/projects/TB330FU-Linux/boot/stage1.sh#L645).
- **Verification:** `xdg-document-portal.service` is `active (running)` with `fusermount3`, `/dev/fuse` is `0666`, `0` orphan packages, `0` `.bak`/`~` files in `/etc`, `tb330fu-firstboot.service` is `disabled`, and `/` usage dropped from `19G` (`45%`) to `17G` (`39%`, `26G` free).

### `2026-12-30 17:21 +05:30` — Stage 57: TB330FU RAM Research & Tier 1/2 Optimization (`VERIFIED ON PHYSICAL TABLET`)
- **Memory reconnaissance ([stage-57-ram-optimization.md](file:///home/max/projects/TB330FU-Linux/docs/stage-57-ram-optimization.md)):**
  - Verified `MemTotal = 3,905,348 kB` (`3.72 GiB`), `624.86 MiB` DT `reserved-memory` (`464.00 MiB` reusable `ssmr-reserved-cma_memory` + `~160.86 MiB` `no-map`/firmware carveouts), MGLRU `0x0003`, PSI enabled, and baseline `2 GiB lz4` zram with empty `/etc/sysctl.d/`.
- **Tier 1 (Kernel VM, ZRAM, OOM):**
  - Updated [tb330fu-zram](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-zram) to `4 GiB` `zstd` (with `lz4` fallback).
  - Added [99-tb330fu-vm.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/sysctl.d/99-tb330fu-vm.conf) (`vm.swappiness=150`, `vm.page-cluster=0`, `vm.watermark_boost_factor=0`, `vm.watermark_scale_factor=125`, `vm.vfs_cache_pressure=50`, `vm.dirty_background_bytes=16777216`, `vm.dirty_bytes=67108864`).
  - Enabled `systemd-oomd.service` + `systemd-oomd.socket`.
- **Tier 2 (Systemd & Userspace Caps):**
  - Added [tailscaled.service.d/memory.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tailscaled.service.d/memory.conf) (`GOMEMLIMIT=40MiB`, `GOGC=25`), [tmp.mount.d/size.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tmp.mount.d/size.conf) (`size=512M`), [journald.conf.d/tb330fu.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/journald.conf.d/tb330fu.conf) (`RuntimeMaxUse=16M`), and [90-tb330fu-ram.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/environment.d/90-tb330fu-ram.conf) (`NO_AT_BRIDGE=1`).
- **Verification:** `/dev/zram0` active at `4G` `zstd`, `sysctl` values applied, `systemd-oomd` active, `/tmp` remounted to `512M`, and `tailscaled.service` cgroup memory dropped from `96.1M` to `21.6M`.
