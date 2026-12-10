# Research Comparison — Existing TB330FU Linux Projects

**Status:** `VERIFIED` (both repositories cloned and inspected directly on 2026-12-10)

## Repositories Verified

| Project | Repository | Default Branch | Last Push (GitHub API) | License |
|---|---|---|---|---|
| **NevedomaZverushka** | `https://github.com/feliksyasnopolski/nevedoma-zverushka` | `master` | `2026-09-08T15:32:53Z` | `GPL-3.0-or-later` (project code; third-party/vendor notices in `docs/LICENSING.md`) |
| **Barley Project** | `https://github.com/Barley-Project/tb330fu-ubuntu` | `main` | `2026-10-15T17:17:17Z` | `GPL-3.0-or-later` (`kernel-modules/` GPL-2.0, `third_party/mkbootimg` Apache-2.0) |

## Architectural Comparison

| Dimension | `feliksyasnopolski/nevedoma-zverushka` | `Barley-Project/tb330fu-ubuntu` |
|---|---|---|
| **Kernel Source & Version** | Stock-derived Android 15 kernel `6.6.82-android15-8-g076ac12bde16-ab13715361-4k` + out-of-tree modules built with Android Clang `r510928` & `pahole` v1.31 (split BTF). | Stock ROW074 `boot-debug.img` (`6.6.30-android15-8`, `gda`), OR self-built `kernel/common` with `kernel-config/tb330fu.config` preserving all exported symbol CRCs. |
| **Boot Method** | Custom `vendor_boot` v4 (`init_boot` fragment replaced) -> static `init.c` + BusyBox `stage1.sh` -> `switch_root` to internal `mmcblk0p52` (or SD fallback), plus charger-mode branch. | Custom `vendor_boot` v4 (`stage1.sh` derived from NevedomaZverushka) -> `switch_root` to `userdata` (`mmcblk0p52`). |
| **Root Filesystem** | Ubuntu/Kubuntu ARM64 (`systemd` as PID 1, `tb330fu-devd`, `rediska` Android property ABI, `graph-executor` for vendor init corpus). | Ubuntu 24.04 ARM64 (`systemd`, `tb330fu-devd` fetched from NevedomaZverushka, `rootfs/build-rootfs.sh` + `make-image.sh`). |
| **Desktop / Wayland** | KDE Plasma + KWin/Wayland + SDDM + Plymouth. | GNOME (Wayland) via `tb330fu-gnome.service` (no DM), optional Plasma fallback. |
| **Display Driver** | Stock `mediatek_drm` (`DSI-1`, `1200x1920`, `/dev/dri/card0`). | Custom `simpledrm` module on LK's framebuffer (90 Hz, 3-buffer scanout ring, backlight class). |
| **GPU Support** | `panfrost.ko` + `gpu_sched.ko` bound to `13040000.mali` (`/dev/dri/renderD128`) + `mtk_gpufreq_wrapper_legacy` -> Mesa/Panfrost (`Mali-G52 r1 MC2`). | Self-contained `panfrost` module (kmsro path through `simpledrm`) + Mesa/Panfrost. |
| **Touchscreen & Stylus** | Normal Linux input path + TB330FU udev/hwdb policy for stylus; Hall-to-`SW_LID` folio proxy. | `uinput` proxy for mutter touchscreen + GNOME OSK; PMIC + keypad drivers for power/vol keys. |
| **Wi-Fi & Bluetooth** | Wi-Fi: retained MediaTek/vendor bring-up + Linux networking policy. BT: retained MediaTek AIDL -> native HCI bridge -> `hci0` / BlueZ (manual startup). | Python replacements of Android WMT loader/launcher (`tb330fu-conn`) -> `wlan0` (5 GHz) and `hci0`. |
| **Audio** | Working: native ALSA/UCM (`alsa/ucm2/`) + PipeWire + WirePlumber. | Not working (`spmstub` stand-in only). |
| **Cameras** | Working: Camera3 -> native capture daemon -> V4L2 (`v4l2loopback-tb330fu`) + HTTP/WS API. | Not working. |
| **Sensors** | Working (accel, gyro, light, step) via Android sensor HAL -> IIO bridge -> `iio-sensor-proxy`. | Not working. |
| **Power / Suspend / CPUFreq** | Suspend/wake verified (`tb330fu-suspend-preflight` releasing `disp_crtc0_wakelock`, WLAN/power-button/pickup wake); charger mode implemented (unplug/transition incomplete). | Battery & vendor `cpufreq_v2` (SSPM + `CPU_DVFS`, A55 500–1800 / A75 850–2000 MHz) work; suspend/resume and SoC temp sensor not working. |
| **Container / Extra** | Not focused on Waydroid. | Waydroid (Android 13 / LineageOS 20 in LXC) works with self-built kernel. |
| **Installation & Recovery** | Build-only repo; requires user's own stock `vendor_boot`, modules, and target Android libs. | Explicit `fastboot` flash workflow (`vendor_boot_a`, `userdata`, optional `boot_a`), BROM + `mtkclient` + `expdb` (`blklog`) crash log recovery. |

## Reusability & Licensing Assessment

- **Legally Reusable (with GPL-3.0-or-later / GPL-2.0 / Apache-2.0 compliance):**
  - `stage1` / `init.c` / `tb330fu-devd` concepts and tooling (`GPL-3.0-or-later`).
  - `third_party/mkbootimg` (`Apache-2.0`) and `vendor_boot` repacking/validation scripts (`GPL-3.0-or-later`).
  - Kernel module patches/adapters (`GPL-2.0`) and `kernel/common` CRC-preserving build/verification scripts (`crc-compare.py`, `loadsim.py`).
  - ALSA UCM2 configs and udev/hwdb rules (`nevedoma-zverushka`).
- **Not Redistributable (Must Be Extracted From Our Own Tablet/Firmware):**
  - Stock `boot.img`, `vendor_boot.img`, `dtbo.img`, proprietary `.ko` vendor modules, MediaTek CONNSYS/Wi-Fi/BT firmware, NVRAM/calibration data, and stock Android `/vendor` shared libraries.

## Engineering Takeaway

- **`nevedoma-zverushka`** proves that full hardware integration (including `mediatek_drm`, Panfrost, ALSA/PipeWire audio, IIO sensors, cameras, and suspend/resume) is achievable on the TB330FU by retaining selected MediaTek/Android vendor daemons behind clean Linux interfaces.
- **`tb330fu-ubuntu`** provides a remarkably clean, reproducible build/verification pipeline (`crc-compare.py`, `loadsim.py`, `build-vendor-boot.sh`, `tb.sh` debug loop, `expdb` crash log parser) and proves that `kernel/common` can be rebuilt with extra Linux features (namespaces, zram, squashfs) without breaking stock vendor module CRCs.
- Our own distribution can combine the **reproducible build & verification discipline** of `tb330fu-ubuntu` with the **full-hardware Linux interface bridges** (DRM, audio, suspend, sensors) demonstrated by `nevedoma-zverushka`, while building a lightweight custom Wayland tablet/cyberdeck userspace instead of heavy GNOME or full KDE Plasma.
