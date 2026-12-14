# Stage 24 — Native Display and Touchscreen Diagnosis & Implementation Plan

**Status:** `DIAGNOSIS & PLAN COMPLETE / NO FLASH / NO ROOTFS OR USB-NCM CHANGES`
**Date:** `2026-12-15`
**Target:** Lenovo Tab M11 Wi-Fi (`TB330FU` / `barley_row_wifi`, `ZUI 17.0.502`, `6.6.118-android15-8-g0393b5aebcd1-4k`)

---

## 1. Hardware Compatibility Report

| Subsystem / Component | Status | Evidence | Missing / Next Verification |
|---|---|---|---|
| **LK Display Pipeline (`OVL0`, `DSI0`, `DISP_PWM0`)** | **CONFIRMED** | Live `tb330fu_ovl.ko` + `tb330fu_con.ko` on hardware (`fb_base=0x7bce0000`, `pitch=4864`, `1200x1920`, `90 Hz`, `nt36523n_dsi_vdo_tcl_drv`) | None for scanout; `simpledrm` needed for `/dev/dri/card0` |
| **Linux DRM (`/dev/dri/card0` via `tb330fu_fb` + `simpledrm`)** | **MISSING (NOT YET PORTED TO `6.6.118`)** | `# CONFIG_DRM_SIMPLEDRM is not set`, `# CONFIG_SYSFB_SIMPLEFB is not set` in `boot-debug` config; reference `kernel-modules/{fb,simpledrm}` proven on `6.6.30` | Port `tb330fu_fb.ko` + `simpledrm.ko` (`tb330fu_shim.c` + `tb330fu_flip.inc`) to `6.6.118` with `fb_base=0x7bce0000` and verify `BTF`/GKI exports |
| **Backlight (`DISP_PWM0` `0x1100e000`)** | **STATIC EVIDENCE** | DT node `disp_pwm0@1100e000` present on live tablet; `CONFIG_BACKLIGHT_CLASS_DEVICE=y` in `boot-debug`; `simpledrm` registers `/sys/class/backlight/tb330fu_bl` | Physical brightness & DPMS blanking test after `simpledrm.ko` loads |
| **Android `mediatek-drm.ko` Stack** | **UNSUITABLE / BROKEN ON LINUX BOOT** | `VID_20261214_233923.mp4` (`frame_025.jpg`): `disp_wdma0` failed (`WDMA0 need larb dev`) and triggered reset; requires full Android SMI/IOMMU/LARB/DVFSRC/MTEE stack | Do not use for Stage 24; use `tb330fu_fb` + `simpledrm` |
| **SPI Controller (`spi0@1100a000`, `spi-mt65xx.ko`)** | **STATIC EVIDENCE** | Live DT node `/sys/firmware/devicetree/base/spi0@1100a000` (`status=okay`); `spi-mt65xx.ko` (`6.6.118`) passes `loadsim` (`0` errors) | Physical `insmod` test over SSH |
| **Novatek `NVT36523N` Touch (`nvt_36523n.ko`)** | **STATIC EVIDENCE** | Live DT `/sys/firmware/devicetree/base/spi0@1100a000/touch@0` (`compatible="himax,hxcommon","novatek,NVT-ts-spi"`, `novatek,irq-gpio`, `novatek,reset-gpio`, `novatek,pen-support`); panel is `nt36523n_dsi_vdo_tcl_drv`; `nvt_36523n.ko` (`6.6.118`) + 7-module closure passes `loadsim` (`56/56`, `0` errors); firmware `novatek_ts_tcl_fw.bin` / `novatek_ts_fw.bin` present in extracted vendor firmware | Verify `/lib/firmware/novatek_ts_*.bin` availability on tablet, test `insmod` over SSH, inspect `/dev/input/event*` capabilities (`evtest` / `libinput`) |
| **Touchscreen Linux Input & Orientation** | **UNTESTED** | `nvt_36523n.ko` registers Linux `input` devices (`allocate input device`, `register pen input device`); portrait `1200x1920` panel requires `orientation=3` (`RIGHT_UP`) in `simpledrm` | Verify raw touch coordinates, `KEY_*`/`BTN_*` quirks, and DRM/compositor mapping physically |

---

## 2. Reference Project Comparison

| Area | Reference A (`tb330fu-ubuntu`) | Reference B (`nevedoma-zverushka`) | Our Tablet (`TB330FU`, `ZUI 17.0.502`) | Decision for Stage 24 |
|---|---|---|---|---|
| **Display DRM** | `tb330fu_fb.ko` + patched `simpledrm.ko` (`tb330fu_flip.inc`, `tb330fu_shim.c`), `fb_base=0x7c8e0000` (`8 GiB`) | Explored `mediatek-drm.ko` | `tb330fu_ovl` + `tb330fu_con` working at `fb_base=0x7bce0000` (`4 GiB`), `pitch=4864` | **Port `tb330fu_fb` + `simpledrm` to `6.6.118` with `fb_base=0x7bce0000`** |
| **Backlight** | `DISP_PWM0` (`0x1100e000`) integrated inside `simpledrm` (`tb330fu_bl`) | Stock `leds-mtk-disp` | `disp_pwm0@1100e000` in live DT, `CONFIG_BACKLIGHT_CLASS_DEVICE=y` | **Use `tb330fu_bl` inside `simpledrm`** (avoids `backlight_device_get_by_name` protected export issue) |
| **Touchscreen** | `himax_mmi.ko` (`hx83102j` panel) + `tb330fu-touchd` uinput filter | `himax_mmi` / `nvt_36523n` closure | `nt36523n_dsi_vdo_tcl_drv` panel + `nvt_36523n.ko` + `novatek,NVT-ts-spi` DT node | **Load `nvt_36523n.ko` closure** (`hq_kallsyms` → `hqsys_pcba` → `hqsysfs` → `i2c-hid` → `mtk_disp_notify` → `spi-mt65xx` → `nvt_36523n`), then verify `input` events |

---

## 3. Step-by-Step Implementation Plan (One Subsystem at a Time)

### Phase 1 — Native Display (`/dev/dri/card0` + `/sys/class/backlight/tb330fu_bl`)
1. **Host-side port:** Copy `research/reference-tb330fu-ubuntu/kernel-modules/fb/` and `simpledrm/` into `kernel-modules/fb/` and `kernel-modules/simpledrm/`.
2. **Calibrate to `ZUI 17.0.502` (`4 GiB`):** Set default `fb_base = 0x7bce0000UL`, `fb_size = 0x1f20000UL`, `stride = 4864`, `width = 1200`, `height = 1920`, `orientation = 3`.
3. **Compile & verify against `6.6.118` (`build/tb330fu-kernel`):**
   - Run `patch_simpledrm.py` against `upstream/kernel-common/drivers/gpu/drm/tiny/simpledrm.c` (verify all exact-match assertions pass on `6.6.118`, or adapt any `6.6.30`→`6.6.118` diff minimally).
   - Build `tb330fu_fb.ko` and `simpledrm.ko` with Android Clang `r510928` + `vmlinux.symvers`.
   - Verify BOTH pass `python3 scripts/verify-module-load-order.py` (`btf=True`, `0` unresolved symbols, `0` GKI protected exports).
4. **Live isolated test over SSH (no flash required):**
   - Copy `tb330fu_fb.ko` and `simpledrm.ko` to `/tmp/` on the running tablet via `scp` over `192.168.7.2`.
   - `insmod tb330fu_fb.ko` → `insmod simpledrm.ko` and verify:
     - `tb330fu_con` cleanly hands off via `MARK_REQ`/`MARK_ACK`.
     - `/dev/dri/card0` (`DSI-1`, `1200x1920@90Hz`, `panel orientation = RIGHT_UP`) appears.
     - `/sys/class/backlight/tb330fu_bl/brightness` adjusts physical backlight smoothly.
     - Draw a test frame (`modetest` or `/dev/dri/card0` dumb-buffer script) and confirm visible on screen.

### Phase 2 — Touchscreen (`Novatek NVT36523N` → `/dev/input/event*`)
1. **Verify firmware & module closure:** Confirm `novatek_ts_tcl_fw.bin` and `novatek_ts_fw.bin` are present in `/lib/firmware/` (stage via `/tmp/` or `/lib/firmware/` if missing).
2. **Live isolated test over SSH (no flash required):**
   - Load in verified order: `hq_kallsyms.ko` → `hqsys_pcba.ko` → `hqsysfs.ko` → `i2c-hid.ko` → `mtk_disp_notify.ko` → `spi-mt65xx.ko` → `nvt_36523n.ko`.
   - Verify `/proc/interrupts`, `dmesg` (`NVT-ts` probe, firmware checksum/version), and `/sys/class/input/event*`.
   - Test physical finger touch and stylus (if used) with `evtest` / `libinput debug-events`.
   - Check if `nvt_36523n.ko` advertises spurious `KEY_*`/`BTN_LEFT` mouse capabilities; if so, add an `evdev`/uinput or `udev` rule cleanly (without breaking `tb330fu-usb-ncm` or `sshd`).

### Phase 3 — Persistence (Only After Phase 1 & 2 Physically Succeed)
- Only after both `/dev/dri/card0` + `tb330fu_bl` and `nvt_36523n` are physically verified over SSH, integrate them cleanly into `systemd` / `stage1` (preserving USB-NCM, SSH, `v0.3-arch-ssh-usb-ncm` snapshot, and all backups), and seek separate explicit approval if any `vendor_boot_a` flash is needed.
