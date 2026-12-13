# TB330FU to Arch Linux ARM (`aarch64`) Hardware Integration Blueprint (Stage 8B — Priority 8)

**Status:** `PROPOSED` (architecture grounded in `firmware/`, `upstream/nevedoma-zverushka`, and `upstream/tb330fu-ubuntu`; `NOT TESTED ON PHYSICAL TABLET`)

---

## 1. Distribution Foundation (Arch Linux ARM)

`TB330FU-Linux` targets **Arch Linux ARM (`aarch64`)** with `systemd` as PID 1, `pacman` (`IgnorePkg = linux-aarch64 linux-aarch64-headers tb330fu-kernel`), and `bash` — **not** Ubuntu. Stock Android firmware and the two Ubuntu community ports serve strictly as kernel, DTB, module, and hardware-init references.

---

## 2. Subsystem Integration Matrix for Arch Linux ARM

| Subsystem | Kernel Requirement | Vendor Firmware Needed | Userspace Integration & Arch ARM Packages | Status |
|---|---|---|---|---|
| **Boot & Storage (`eMMC` / `SD`)** | Built-in or `stage1` `.ko` (`clk-mt6768`, `pinctrl-mt6768`, `mtk-pmic-wrap`, `mtk-scpsys`, `mtk-mmc`) | None | `stage1` BusyBox initramfs -> `switch_root` -> `systemd`, `e2fsprogs` | `VERIFIED IN QEMU`; `NOT TESTED ON PHYSICAL TABLET` |
| **Device Nodes** | Enable `CONFIG_DEVTMPFS=y` & `CONFIG_DEVTMPFS_MOUNT=y` in custom kernel (keep `tb330fu-devd` for MediaTek aliases/permissions) | None | `systemd-udevd` (`systemd`) + `tb330fu-devd` | `VERIFIED IN QEMU` (`tb330fu-devd`) |
| **DRM / KMS Display** | Stock `mediatek-drm.ko` stack (or `simpledrm` fallback for terminal bring-up) | None | KMS `/dev/dri/card0`; later `wlroots`/`labwc` (`pacman`: `libdrm`, `wayland`) | `PROPOSED` / `NOT TESTED ON PHYSICAL TABLET` |
| **GPU (`Mali-G52 MC2`)** | Out-of-tree `panfrost.ko` + `gpu_sched.ko` + `mtk_gpufreq_wrapper_legacy.ko` | None | `pacman`: `mesa` (Panfrost Gallium), `mesa-utils` (`eglinfo`/`glmark2`) | `panfrost.ko` compile `VERIFIED`; HW `NOT TESTED` |
| **Touchscreen & Folio** | `himax_mmi.ko` / `nvt_36523n.ko` (`vendor_dlkm`) + `hall_mod.ko` | `Himax_firmware_boe.bin` or `novatek_ts_*.bin` (from `/vendor/firmware`) | `libinput` (`systemd-udevd` hwdb/rules) + folio `SW_LID` helper | `NOT TESTED ON PHYSICAL TABLET` |
| **Audio** | `snd-soc-mt6768-afe.ko`, `snd-soc-mt6358.ko`, `mt6768-mt6358.ko`, `snd-soc-aw883xx.ko`, `mt6358-accdet.ko` | `aw883xx_acf.bin`, `awinic_params.bin` | `pacman`: `alsa-utils`, `alsa-ucm-conf` (+ custom TB330FU UCM2 from `nevedoma-zverushka` GPL), `pipewire`, `wireplumber` | `PROPOSED` / `NOT TESTED ON PHYSICAL TABLET` |
| **Wi-Fi (`MT6631` / `soc1_0`)** | `wmt_drv.ko`, `wmt_chrdev_wifi.ko`, `wlan_drv_gen4m_6768.ko`, `cfg80211.ko`, `mac80211.ko` | `WIFI_RAM_CODE_soc1_0_1a_1.bin`, `soc1_0_ram_*`, `WMT_SOC.cfg`, `wifi.cfg`, `txpowerctrl.cfg` | Clean-room Linux WMT launcher (`tb330fu-conn` pattern) + `pacman`: `iwd`, `wireless-regdb`, `systemd-networkd` | `PROPOSED` / `NOT TESTED ON PHYSICAL TABLET` |
| **Bluetooth** | `bt_drv_connac1x.ko` + `bluetooth` + `rfkill` + HCI shim | `soc1_0_ram_bt_1a_1_hdr.bin`, `BT_FW.cfg` | `pacman`: `bluez`, `bluez-utils` (`bluetoothd`) | `PROPOSED` / `NOT TESTED ON PHYSICAL TABLET` |
| **USB-C Gadget & Host** | `musb_hdrc.ko`, `phy-mtk-tphy.ko`, `aw35615_whole.ko`, `USB_CONFIGFS_NCM=y` | None | `tb330fu-usb-ncm.service` (`iproute2`, `openssh` over `usb0` `192.168.7.2/24`); USB 2.0 host (`usbutils`, `r8152`/`cdc_ether`) | `IMPLEMENTED BUT NOT TESTED` (`service`) |
| **Battery / Power / ZRAM** | `mt6358_battery.ko`, `mt6370-charger.ko`, `CPU_DVFS.ko`, `zram.ko` | None | `tb330fu-zram.service`, `pacman`: `upower`, `tlp`/`power-profiles-daemon` (optional) | `NOT TESTED ON PHYSICAL TABLET` |
| **Sensors / Cameras** | `hf_manager.ko`, `*hub.ko`, `ccu_isp4.ko` | `lib3a.ccu`, `remoteproc_scp` | Deferred behind terminal & core hardware milestones; future `iio-sensor-proxy` | `PROPOSED` (deferred) |
