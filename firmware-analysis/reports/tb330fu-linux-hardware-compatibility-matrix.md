# TB330FU-Linux 25-Subsystem Hardware Compatibility Matrix (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` + `VERIFIED FROM STOCK FIRMWARE` + `VERIFIED ON HOST` (`NOT TESTED ON PHYSICAL LINUX`)

| # | Subsystem | Hardware Identified | Stock Driver | Stock Firmware | Linux Driver | Kernel Support | Userspace Support | QEMU Tested | Physical Linux Tested |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **CPU** | `MT8786V/N` (`6×A55 + 2×A75`) | Built-in | — | Built-in ARM64 | `VERIFIED ON HOST` | `systemd`/Arch ARM | `VERIFIED` (`virt`) | `NOT TESTED` |
| 2 | **RAM** | `3,905,668 kB` LPDDR4X | Built-in | — | Built-in + `zram` | `VERIFIED ON HOST` | `tb330fu-zram` | `VERIFIED` | `NOT TESTED` |
| 3 | **eMMC** | `11230000.mmc` (`54` parts) | `mtk_mmc.ko`, `cqhci.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` (0 CRC err) | `ext4` / `stage1` | `VERIFIED` (`vda`) | `NOT TESTED` |
| 4 | **Display** | `1200×1920` @ `90 Hz` DSI | `mediatek_drm.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | Wayland / KMS | `NOT TESTED` | `NOT TESTED` |
| 5 | **Backlight** | `leds_mtk` / panel BL | `leds_mtk.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | `sysfs` / `systemd-backlight` | `NOT TESTED` | `NOT TESTED` |
| 6 | **GPU** | `Mali-G52 MC2` | `mali_kbase_mt6768_r49.ko` | — | `panfrost.ko` (compile OK) or `mali_kbase` | `VERIFIED ON HOST` | Mesa Panfrost | `NOT TESTED` | `NOT TESTED` |
| 7 | **Touchscreen** | `NVTCapacitiveTouchScreen` | `nvt_36523n.ko` | `novatek_ts_*.bin` | Vendor `.ko` + FW in rootfs | `VERIFIED ON HOST` | `libinput` | `NOT TESTED` | `NOT TESTED` |
| 8 | **Power button** | `mtk-pmic-keys` (`event0`) | `mtk-pmic-keys` | — | Built-in / `.ko` | `VERIFIED ON HOST` | `systemd-logind` | `NOT TESTED` | `NOT TESTED` |
| 9 | **Volume buttons** | `mtk-kpd` (`event1`) | `mtk-kpd` | — | Built-in / `.ko` | `VERIFIED ON HOST` | `evdev` / `libinput` | `NOT TESTED` | `NOT TESTED` |
| 10 | **Audio** | `mt6768-mt6358` AFE | `snd_soc_mt6768_afe.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | ALSA + PipeWire | `NOT TESTED` | `NOT TESTED` |
| 11 | **Speakers** | 4× Awinic `aw883xx` | `snd_soc_aw883xx.ko` | `aw883xx_acf.bin` | Vendor `.ko` + FW in rootfs | `VERIFIED ON HOST` | PipeWire / UCM2 | `NOT TESTED` | `NOT TESTED` |
| 12 | **Microphones** | `mt6358` PMIC ADC | `snd_soc_mt6358.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | PipeWire | `NOT TESTED` | `NOT TESTED` |
| 13 | **Headphone jack** | `mt6358_accdet` (`event4`) | `mt6358_accdet.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | ALSA / PipeWire | `NOT TESTED` | `NOT TESTED` |
| 14 | **Battery** | `i2c-7/7-0055` (~`7040 mAh`) | `mt6358_battery.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | `upower` / `sysfs` | `NOT TESTED` | `NOT TESTED` |
| 15 | **Charging** | `i2c-7/7-006a` (`mt6370`) | `mt6370_charger.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | `sysfs` | `NOT TESTED` | `NOT TESTED` |
| 16 | **Thermal** | MT6768 thermal zones | `MTK_INTERNAL_SPM.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | `thermald` / `sysfs` | `NOT TESTED` | `NOT TESTED` |
| 17 | **Wi-Fi** | CONNSYS `soc1_0` (`wlan0`) | `wlan_drv_gen4m_6768.ko` + `wmt_drv.ko` | `WIFI_RAM_CODE_soc1_0_1a_1.bin` etc. | Vendor `.ko` + FW in rootfs | `VERIFIED ON HOST` | `iwd` / `NetworkManager` | `NOT TESTED` | `NOT TESTED` |
| 18 | **Bluetooth** | CONNSYS `soc1_0` | `bt_drv_connac1x.ko` + `btif_drv.ko` | `soc1_0_ram_bt_1a_1_hdr.bin` | Vendor `.ko` + FW in rootfs | `VERIFIED ON HOST` | `BlueZ` | `NOT TESTED` | `NOT TESTED` |
| 19 | **USB-C** | `11200000.usb0` (`musb-hdrc`) | `musb_hdrc.ko` | — | Vendor `.ko` + ConfigFS | `VERIFIED ON HOST` | `tb330fu-usb-ncm` | `NOT TESTED` | `NOT TESTED` |
| 20 | **USB OTG** | `musb-hdrc` + `extcon_usb` | `musb_hdrc.ko` | — | Vendor `.ko` | `VERIFIED ON HOST` | `udev` | `NOT TESTED` | `NOT TESTED` |
| 21 | **Camera** | 2× MIPI CSI (`ccu_isp4`) | `ccu_isp4.ko` + CamHAL3 | `lib3a.ccu` | **Proprietary HAL** | `UNSUPPORTED` (deferred) | Android HAL only | `NOT TESTED` | `NOT TESTED` |
| 22 | **Sensors** | 18 sensors (`hf_manager`) | `scp.ko` + `hf_manager` | — | **Proprietary SCP** | `UNSUPPORTED` (deferred) | Android HAL only | `NOT TESTED` | `NOT TESTED` |
| 23 | **Suspend/Resume** | `mtk_scpsys_mt6768` + `SPM` / `s2idle` | `MTK_INTERNAL_SPM.ko` | — | `tb330fu_wdt_pm.ko` (`s2idle`) | `VERIFIED` (`s2idle` via `tb330fu_wdt_pm`) | `systemd` (`10-tb330fu.conf`) | `NOT TESTED` | `VERIFIED` (`s2idle` + power-key wake) |
| 24 | **Power Mgmt** | `mt6358`/`mt6370` PMIC | `mt6358_regulator.ko` | — | Vendor `.ko` in rootfs | `VERIFIED ON HOST` | `systemd` | `NOT TESTED` | `NOT TESTED` |
| 25 | **Device Tree** | `MT6768` FDT (`156,675` B) | Stock `vendor_boot` DTB | — | Preserved in `vendor_boot` v4 | `VERIFIED ON HOST` | — | `NOT TESTED` | `NOT TESTED` |
