# TB330FU-Linux

**Native Arch Linux ARM (`aarch64`) for the Lenovo Tab M11 (`TB330FU` Wi-Fi / `barley_row_wifi`).**

`TB330FU-Linux` is **not** Termux, a chroot, or an Android container. It replaces Android on `userdata` (`mmcblk0p52`) with a native Linux `6.6.118` + `systemd` + Pacman + DRM/KMS terminal operating system, while keeping a verified path back to stock Android 15.

---

## Current Status

| Area | Status | Details |
|---|---|---|
| **Boot & Userspace** | Working on tablet | Custom `6.6.118` kernel + `stage1` initramfs boots **Arch Linux ARM (`aarch64`)** with `systemd` as PID 1 (`v0.1`–`v0.2`) |
| **USB-NCM & SSH** | Working on tablet | `usb0` (`192.168.7.2/24` ↔ laptop `192.168.7.1/24`), `sshd` active, internet sharing & `pacman` working over USB-C NAT (`v0.3`) |
| **Display, TTY & Input** | Working on tablet | Native DRM/KMS console (`tb330fu_fb.ko` + `simpledrm.ko` + `tb330fu-tty`) with Unicode/Nerd Font rendering (FreeType/Fontconfig), backlight control (`tb330fu_bl`), and authenticated remote keyboard bridge (`tb330fu-kbd`) (`v0.4`) |
| **Rootfs Builder** | Verified on host | Atomic, staged AArch64 rootfs builder (`scripts/build-archarm-rootfs.sh`) with ELF/identity/`e2fsck` verification |
| **Wi-Fi (`wlan0`)** | Blocked | All 12 `wlan_drv_gen4m_6768` modules load cleanly, `wmtd_thread` starts; blocked at `/dev/wmtWifi` (`WMT-CORE: no hif info!` / `g_pdev is NULL`) — see [issue-wifi-bringup.md](docs/issue-wifi-bringup.md) |
| **Bluetooth (`hci0`)** | Investigated | `btif@1100c000` + firmware present; needs `bluetooth.ko`/`hci_uart.ko` packaged and verified WMT init + `btattach` bridge — see [bluetooth-investigation.md](docs/bluetooth-investigation.md) |
| **Touchscreen** | Tested (isolated) | `nvt_36523n.ko` loads and creates `/dev/input/event0` (`NVTCapacitiveTouchScreen`) & `event1` (`lenovo-stylus`) |

---

## Hardware Target

| Component | Specification |
|---|---|
| **Device** | Lenovo Tab M11 (`TB330FU`, `barley_row_wifi`) |
| **SoC** | MediaTek `MT8786V/N` / `MT6768` (ARM64, 6× Cortex-A55 + 2× Cortex-A75) |
| **GPU** | Mali-G52 MC2 |
| **RAM / Storage** | 4 GB RAM / 64 GB eMMC (`userdata` on `mmcblk0p52`) + microSD |
| **Display** | `1200×1920 @ 90 Hz` DSI panel (`nt36523n_dsi_vdo_tcl_drv`), `disp_pwm0` backlight |
| **Connectivity** | MediaTek CONNAC 1.x (`soc1_0`, `18000000.wifi`, `18002000.consys`, `1100c000.btif`) |
| **Stock Baseline** | Android 15 (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`), kernel `6.6.118-android15-8` |

---

## Architecture

```text
Bootloader (LK)
  └─ boot_a + vendor_boot_a (Linux 6.6.118 + stage1 initramfs)
       └─ mounts userdata (mmcblk0p52) -> switch_root
            └─ Arch Linux ARM (systemd PID 1)
                 ├─ tb330fu-usb-ncm + systemd-networkd (usb0: 192.168.7.2/24) + sshd
                 ├─ tb330fu-display (tb330fu_fb.ko + simpledrm.ko -> /dev/dri/card0)
                 └─ tb330fu-tty (DRM/KMS + FreeType/Fontconfig + UTF-8 PTY -> /bin/login)
                      └─ tb330fu-kbd-server <--SSH/Unix socket-- tb330fu-kbd (laptop)
```

---

## Repository Layout

| Path | Purpose |
|---|---|
| `boot/` | Stage-1 initramfs (`init.c`, `stage1.sh`, static BusyBox) with rootfs discovery and recovery shell |
| `src/` | Native C tools: `tb330fu-tty.c` (DRM/KMS Unicode terminal), `tb330fu-kbd.c` / `tb330fu-kbd-server.c` (remote keyboard bridge), `devd/` (uevent/node manager) |
| `kernel-modules/` | Out-of-tree kernel modules (`fb/`, `simpledrm/`, `cfg80211/` with bundled `rfkill_core.o`, etc.) |
| `rootfs/` | Rootfs overlay (`etc/systemd/system/`, `etc/fonts/`, `terminfo/tb330fu.src`, `usr/local/bin/`) |
| `scripts/` | Build, packaging, and verification scripts (`build-tb330fu-kernel.sh`, `build-archarm-rootfs.sh`, `build-tb330fu-tty.sh`, `pack-stage1-ramdisk.sh`, etc.) |
| `tests/` | Host & QEMU test suites (`qemu-boot-test.sh`, `qemu-archarm-test.sh`, `test-remote-kbd.sh`, `test-tb330fu-update.sh`) |
| `docs/` | Engineering [journal.md](docs/journal.md), [ROADMAP.md](ROADMAP.md), stage reports, and hardware investigations |
| `firmware/` | Read-only symlink to stock firmware & backups (never modified) |

---

## Host-Side Quick Start

All builds and QEMU tests run on an `x86_64` Arch Linux host without touching the tablet:

```bash
# 1. Check host dependencies
./scripts/check-host.sh

# 2. Build the Arch Linux ARM (aarch64) rootfs + ext4 image (uses fakeroot, no sudo)
./scripts/build-archarm-rootfs.sh

# 3. Build the DRM/KMS Unicode terminal (host or aarch64)
./scripts/build-tb330fu-tty.sh

# 4. Run host & QEMU verification suites
./tests/test-remote-kbd.sh
./tests/qemu-archarm-test.sh
```

---

## Documentation

- [ROADMAP.md](ROADMAP.md) — Stage-by-stage status from Stage 1 to Stage 27
- [docs/journal.md](docs/journal.md) — Chronological engineering log
- [docs/issue-wifi-bringup.md](docs/issue-wifi-bringup.md) — Current Wi-Fi (`wlan_drv_gen4m_6768` / WMT) investigation
- [docs/bluetooth-investigation.md](docs/bluetooth-investigation.md) — Bluetooth (`btif` / `bt_drv_connac1x`) investigation
- [docs/stage-25-native-tty-display.md](docs/stage-25-native-tty-display.md) & [docs/stage-26-remote-keyboard-bridge.md](docs/stage-26-remote-keyboard-bridge.md) — Display, TTY, and remote keyboard architecture
