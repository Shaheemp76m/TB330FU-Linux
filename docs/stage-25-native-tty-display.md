# Stage 25 — Native On-Device TTY + Display Bring-Up

**Status:** `HOST BUILD & VALIDATION COMPLETE / AWAITING APPROVAL FOR LIVE SSH TEST`
**Date:** `2026-12-15`
**Target:** Lenovo Tab M11 Wi-Fi (`TB330FU` / `barley_row_wifi`, `6.6.118-android15-8-g0393b5aebcd1-4k`)

---

## 1. Existing System State (Inspected Live via SSH)

- **Kernel & Uptime:** `Linux tb330fu 6.6.118-android15-8-g0393b5aebcd1-4k` (`up 46 min`).
- **Active Consoles (`/proc/consoles`):** `ramoops-1`, `tb330fb-1` (`tb330fu_con.ko`), `ttynull0`.
- **Missing VT / Framebuffer Infrastructure:**
  - `/dev/tty0`, `/dev/tty1`, `/dev/fb*`, `/dev/dri/card0`, `/sys/class/vtconsole`, `/sys/class/graphics` **do not exist**.
  - `getty@tty1.service` is `enabled` but **skipped**: `ConditionPathExists=/dev/tty0 was not met`.
  - Kernel config: `CONFIG_TTY=y`, `CONFIG_UNIX98_PTYS=y`, `CONFIG_DRM=y`, `CONFIG_BACKLIGHT_CLASS_DEVICE=y`, **no** `CONFIG_VT`, `CONFIG_VT_CONSOLE`, `CONFIG_FRAMEBUFFER_CONSOLE`, `CONFIG_FB`, `CONFIG_DRM_FBDEV_EMULATION`, or `CONFIG_DRM_SIMPLEDRM`.
- **Verified Framebuffer Reservation (Live DT):**
  - `/sys/firmware/devicetree/base/reserved-memory/mblock-17-framebuffer` has `no-map` and `reg = <0x0 0x7bce0000 0x0 0x1f20000>` (`32,636,928` B).
  - `/sys/firmware/devicetree/base/chosen/atag,videolfb-*` confirms `nt36523n_dsi_vdo_tcl_drv`, `1200x1920`, `pitch=4864`, `90 Hz`, `eBGRA8888`.

---

## 2. TTY & Display Architecture Decision

- **Why `getty@tty1` cannot work on stock GKI `6.6.118`:** `CONFIG_VT` is a core built-in boolean disabled in Android GKI (`6.6.118`), so `/dev/tty0` and `fbcon` do not exist without replacing `boot_a`.
- **Chosen Solution (Zero flash / preserves GKI kernel + USB-NCM + SSH):**
  1. **Display (`tb330fu_fb.ko` + `simpledrm.ko`):**
     - Ported from `Barley-Project/tb330fu-ubuntu` and calibrated to `ZUI 17.0.502` (`4 GiB`):
       - `fb_base = 0x7bce0000UL` (`tb330fu_fb.c`)
       - `buf1 = 0x7c5c8000UL`, `buf2 = 0x7ceb0000UL` (`tb330fu_flip.inc`, strictly inside `mblock-17-framebuffer` `[0x7bce0000, 0x7dc00000)`)
       - `1200x1920@90Hz`, `stride=4864`, `DSI` connector, `orientation=3` (`RIGHT_UP`), integrated `DISP_PWM0` (`0x1100e000`) backlight `/sys/class/backlight/tb330fu_bl` (`max_brightness=1023`).
       - `tb330fu_con_handshake()` sends `0x54583330` / waits for `0x54583331` so `tb330fu_con` stops drawing cleanly on first DRM commit.
  2. **Local Login Terminal (`src/tb330fu-tty.c` → `tb330fu-tty`):**
     - Self-contained static `aarch64` DRM/KMS dumb-buffer PTY terminal (`120x37` cells in `1920x1200` landscape using Terminus `16x32` font from `fonts.h`).
     - Spawns a real PTY (`posix_openpt`) running `/bin/login` (supports `tb330fu` non-root login, PAM, job control, ANSI colors, respawn on logout) and reads `/dev/input/event*` keyboards directly.

---

## 3. Files Changed & Staged (`build/stage25/`)

- [tb330fu_fb.c](file:///home/ross/projects/TB330FU-Linux/kernel-modules/fb/tb330fu_fb.c) — `fb_base=0x7bce0000UL`
- [kernel-modules/simpledrm/](file:///home/ross/projects/TB330FU-Linux/kernel-modules/simpledrm/patch_simpledrm.py) (`patch_simpledrm.py`, `tb330fu_shim.c`, `tb330fu_flip.inc` with `buf1=0x7c5c8000UL`, `buf2=0x7ceb0000UL`)
- [tb330fu-tty.c](file:///home/ross/projects/TB330FU-Linux/src/tb330fu-tty.c) — KMS/DRM PTY `/bin/login` terminal
- Staging outputs in `build/stage25/`:
  - `tb330fu_fb.ko` (`SHA-256: e9b66171f7590268ed996e3a290b44543a068a76782cbf1db3c154561a3b0c86`)
  - `simpledrm.ko` (`SHA-256: c66a9f24770f9adcd74218dd50b257b812f966d0b32cdbfef4a28b33355fd949`)
  - `tb330fu-tty` (`SHA-256: 06c45799de629dec3df4b1b1ef74d80f83e6221a9eecc50d10020d4a2b32733b`)

---

## 4. Host Validation Results (`ALL PASS`)

- `patch_simpledrm.py` on `upstream/kernel-common/drivers/gpu/drm/tiny/simpledrm.c` (`6.6.118`): `sd_main.c written (41989 bytes)` — all assertions matched.
- `vermagic`: `6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`.
- `verify-module-load-order.py`:
  - `tb330fu_fb.ko`: `imports=32, exports=3, btf=True`
  - `simpledrm.ko`: `imports=144, exports=55, btf=True`
  - `LOADSIM_SUMMARY: modules=2 failures=0` (zero GKI protected symbol violations).
- `./build/stage25/tb330fu-tty-host --headless-test`: `TB330FU_TTY_HEADLESS_TEST: PASS (120x37 cells)`.

---

## 5. Controlled Live SSH Test Plan (Awaiting Explicit Approval)

No modules or binaries have been copied to the tablet yet. Upon approval:
1. `scp` `tb330fu_fb.ko`, `simpledrm.ko`, and `tb330fu-tty` to `/tmp/` on `tb330fu@192.168.7.2` (leaves rootfs untouched in RAM).
2. Load `sudo insmod /tmp/tb330fu_fb.ko` and `sudo insmod /tmp/simpledrm.ko`.
3. Verify `/dev/dri/card0`, `/sys/class/backlight/tb330fu_bl`, and `dmesg` (`tb330fu_con` handoff).
4. Start `sudo /tmp/tb330fu-tty` in background/systemd-run and verify the tablet screen shows `tb330fu login:`.
5. Test logging in as `tb330fu`, running shell commands, and adjusting `/sys/class/backlight/tb330fu_bl/brightness`.

**Rollback:** Because all artifacts live in `/tmp/` and are loaded dynamically, `pkill tb330fu-tty` or rebooting leaves the running system (`v0.3-arch-ssh-usb-ncm`) completely unchanged.
