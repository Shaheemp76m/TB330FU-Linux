# ADR-0001: ARM64 Rootfs Distribution & Wayland Desktop Stack

**Status:** `PROPOSED` (not yet validated on target hardware)
**Date:** `2026-12-10`

## 1. Problem
Select an ARM64 (`aarch64`) Linux userspace distribution and Wayland graphical stack for the Lenovo Tab M11 (`TB330FU`, 4 GB RAM, Mali-G52 MC2) that:
- Supports `systemd`, Mesa/Panfrost, PipeWire, BlueZ, and `iio-sensor-proxy`.
- Remains responsive within a 4 GB RAM budget.
- Is reproducible from an Arch Linux `x86_64` build host.
- Can evolve into a custom tablet-first & cyberdeck workstation UI.

## 2. Options Considered

### A. Rootfs Distribution
1. **Debian ARM64 (`bookworm` / `trixie` via `debootstrap` / `mmdebstrap`):**
   - *Pros:* Minimal base footprint, reproducible `mmdebstrap`/`debootstrap` builds from Arch Linux, rock-solid `aarch64` package availability (including security/cyberdeck tools), predictable `systemd` + Mesa/Panfrost.
   - *Cons:* Older Mesa in `stable` (`bookworm`) compared to `trixie`/Ubuntu 24.04 (Panfrost on Mali-G52 benefits from newer Mesa).
2. **Ubuntu 24.04 ARM64 (`noble`):**
   - *Pros:* Proven by both `nevedoma-zverushka` and `tb330fu-ubuntu`; modern Mesa/Panfrost, `systemd`, PipeWire.
   - *Cons:* Heavier default ecosystem (Snapd unless stripped), slightly higher baseline RAM if not pruned.
3. **Arch Linux ARM (`aarch64`):**
   - *Pros:* Matches host Arch workflow, newest Mesa/Panfrost.
   - *Cons:* Rolling breakage risk on embedded/vendor-bridged targets, less reproducible rootfs bootstrapping from `x86_64` without `pacstrap`/ARM mirror pinning.

### B. Wayland Desktop Stack
1. **GNOME / Phosh (`tb330fu-ubuntu` uses GNOME):**
   - *Pros:* Mature touch + OSK support.
   - *Cons:* Heavy RAM usage on 4 GB (~1.2–1.5 GB idle); less customizable for a dark technical cyberdeck shell.
2. **KDE Plasma / Plasma Mobile (`nevedoma-zverushka` uses Plasma):**
   - *Pros:* KWin/Wayland works with `mediatek_drm` + Panfrost; good touch/rotation/PowerDevil integration.
   - *Cons:* Full Plasma is heavier than a minimal compositor; Qt/QML dependencies are large.
3. **Lightweight Wayland Compositor (e.g., `sway` / `labwc` / `wayfire` or custom Qt/QML shell over `wlroots`):**
   - *Pros:* Minimal RAM footprint (<250–400 MB idle), fast, ideal for 4 GB RAM and cyberdeck keyboard/mouse + touch workflows.
   - *Cons:* Requires configuring/building touch gestures, OSK (`squeekboard` / `wvkbd`), and quick-settings UI ourselves.

## 3. Proposed Decision (`PROPOSED`)
- **Userspace:** **Debian ARM64 (`trixie` / testing)** or **minimal Ubuntu 24.04 ARM64 (without Snapd)** built reproducibly via `mmdebstrap`/`debootstrap` + `qemu-aarch64-static`.
- **Desktop:** Start Phase 6/7 bring-up with a **minimal Wayland compositor** (`labwc` or `sway` + `wvkbd` OSK) to validate DRM/Panfrost/touch with minimal RAM overhead, then layer our custom dark tablet/cyberdeck shell on top.

## 4. Risks & Reversibility
- **Reversibility:** High — userspace rootfs lives on `userdata` (`mmcblk0p52`) or SD card (`mmcblk1p1`) and can be rebuilt independently of the kernel/bootloader.
- **Risks:** `NOT TESTED` on `TB330FU` hardware; Mesa/Panfrost and `mediatek_drm` compatibility on `6.6.118-android15-8` remain `UNKNOWN` until Phase 6.
