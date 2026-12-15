# TB330FU-Linux — Implementation Roadmap (Stages 1–13)

Status labels: `VERIFIED`, `IMPLEMENTED BUT NOT TESTED`, `PROPOSED`, `NOT IMPLEMENTED`, `BLOCKED`, `UNSUPPORTED`, `NOT TESTED ON PHYSICAL DEVICE`.

| Stage | Milestone | Status | Evidence / Notes |
|---|---|---|---|
| **Stage 1** | Repository & storage audit | `VERIFIED` | Audited `3e3767f`, `.gitignore`, `firmware` symlink (`11G`, immutable) |
| **Stage 2** | ARM64 Arch Linux ARM userspace | `VERIFIED` (QEMU) | `scripts/build-archarm-rootfs.sh` -> `build/archarm-rootfs.ext4` (`ID=tb330fu-linux`, `aarch64`) |
| **Stage 3** | `systemd` as PID 1 (QEMU) | `VERIFIED` (QEMU) | `tests/qemu-archarm-test.sh` passed: `systemd 262.2-1` PID 1 + `journald`/`udevd`/`logind`/`networkd`/`sshd`/`tb330fu-devd` all `active` |
| **Stage 4** | Complete terminal environment | `VERIFIED` (QEMU) | `tb330fu` non-root `bash 5.3.20-1` login + `sudo` + interactive TTY (`scripts/qemu-interactive.sh`) |
| **Stage 5** | Pacman package management | `VERIFIED` (QEMU offline) | `pacman 7.1.0.r9.g54d9411-4` (`pacman -Q` + `IgnorePkg = linux-aarch64 linux-aarch64-headers tb330fu-kernel` verified; online `-Sy` in QEMU not tested) |
| **Stage 6** | Networking & SSH (`usb0` / QEMU) | `VERIFIED` (QEMU `eth0` & `sshd`) | `systemd-networkd` (`eth0 UP 10.0.2.15/24`) + `sshd` (`openssh 10.6p2-1`) `active` in QEMU; `tb330fu-usb-ncm` (`usb0`) `NOT TESTED ON PHYSICAL DEVICE` |
| **Stage 7** | Signed update system (`tb330fu-update`) | `VERIFIED` (host suite) | `rootfs/overlay/usr/local/sbin/tb330fu-update` + `scripts/make-update-bundle.sh`: Ed25519 signature, SHA-256, category separation, backup & rollback (`tests/test-tb330fu-update.sh` 5/5 passed) |
| **Stage 8** | Stock firmware forensic analysis | `VERIFIED` | `110` files, `422` `.ko`s (`0` CRC mismatches), `vendor_boot` v4, `*_dlkm`, DTB/DTBO, `26` FW blobs |
| **Stage 9** | Hardware research & compat matrix | `VERIFIED` (host forensics & kernel ABI) | All subsystems mapped (`kernel/stock.config`, `nevedoma-zverushka`, `tb330fu-ubuntu`); `build/tb330fu-kernel/Image` (`6.6.118`) compiled with `0` CRC mismatches vs `boot.img` & `0` broken imports across `344` vendor `.ko`s (`NOT TESTED ON PHYSICAL DEVICE`) |
| **Stage 10** | Hardware diagnostics (`tb330fu-hwtest`) | `VERIFIED` (host text + JSON) | `rootfs/overlay/usr/local/bin/tb330fu-hwtest`: 17-subsystem read-only diagnostics (`--json` validated); `NOT TESTED ON PHYSICAL DEVICE` |
| **Stage 11** | First-boot, initramfs & recovery suite | `VERIFIED IN QEMU` | `stage1.sh` (`UUID=`/`LABEL=`, `ERR_*` codes, `/run/tb330fu-boot.log` handoff), `qemu-boot-test.sh` (5/5), `test-initramfs.sh` (3/3), `test-recovery.sh` (4/4), `test-update-recovery.sh`, `boot.img` v4 pack/validate |
| **Stage 12** | Stock recovery & `vendor_boot` v4 | `VERIFIED ON HOST` (`NO-GO` physical) | Firmware completeness & recovery matrix, `repack-vendor-boot-v4.py`, `validate-vendor-boot-v4.sh`, `test-vendor-boot-v4.sh`, `installation-readiness.md` (`NO-GO` until unlock/SP Flash verified) |
| **Stage 13–14** | Recovery audit & auth analysis | `VERIFIED ON HOST` (Readiness **Level 1**, **`NO-GO`**) | Corrected from Level 3: `Rescue.cmd` scatter `.txt` missing (`.t`/`.x` encrypted), `flash.xml` `FormatAll` unverified, `SLA`/`DAA` & Software Fix `NOT TESTED`; GUI/Wayland `PROPOSED` |
| **Stage 15A–B** | Live ADB recon & driver integration | `VERIFIED ON HOST` & `ADB` | `11/11` priority drivers `0` bad CRCs (`audit-driver-integration.py`), `25`-subsystem `tb330fu-hwtest`, `10-usb-ncm.network`, `modules-load.d/tb330fu.conf`, physical test/boot plans (`NOT TESTED ON PHYSICAL LINUX`) |
| **Stage 16–22** | Bootloop recovery & reference reconstruction | `VERIFIED ON PHYSICAL DEVICE` | Booted native Arch Linux ARM (`systemd` PID 1) on physical tablet (`v0.1-first-working-prototype`, `v0.2-arch-systemd-otg`) |
| **Stage 23** | USB-NCM networking & SSH (`usb0`) | `VERIFIED ON PHYSICAL DEVICE` | `usb0` (`192.168.7.2/24` <-> `192.168.7.1/24`), bidirectional ping, `sshd` over USB-C (`v0.3-arch-ssh-usb-ncm`) |
| **Stage 25–26** | Native DRM display, TTY & remote keyboard | `VERIFIED ON PHYSICAL DEVICE` | `tb330fu_fb.ko` + `simpledrm.ko` + `tb330fu-tty` + `tb330fu-kbd` persistent on tablet (`v0.4-display-tty-kbd`), `pacman` working via USB-NCM NAT |
| **Stage 27** | Native Wi-Fi (`wlan_drv_gen4m_6768`) | `BLOCKED` | All 12 modules load (`cfg80211.ko` with bundled `rfkill_core.o` + `CONFIG_NL80211_TESTMODE=1`), `wmtd_thread` starts; blocked at `/dev/wmtWifi` (`WMT-CORE: no hif info!`, `g_pdev is NULL` — see `docs/issue-wifi-bringup.md`) |
