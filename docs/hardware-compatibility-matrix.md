# TB330FU-Linux Physical Installation Hardware Compatibility Matrix (Stage 16)

**Evidence Sources:** Live wireless/USB ADB (`Stage 15A/B`), Stock Firmware (`Stage 8B`), Host ABI Audit (`audit-driver-integration.py`), QEMU (`Stage 11`).  
*Physical Linux runtime is `NOT TESTED` for all subsystems.*

| Subsystem | Required Assessment | Hardware | Stock Android Driver | Firmware | Linux Driver | Kernel Configured | Userspace Integrated | QEMU Tested | Physical Linux Tested |
|---|---|---|---|---|---|---|---|---|---|
| **SoC / CPU** | `MT8786V/N` / `MT6768` | `6×A55 + 2×A75` | Built-in | — | Built-in ARM64 | `YES` | `systemd` | `YES` (`virt`) | `BLOCKED / UNKNOWN` |
| **RAM** | Memory & zram | `3,905,668 kB` | Built-in | — | Built-in + `zram` | `YES` | `tb330fu-zram` | `YES` | `BLOCKED / UNKNOWN` |
| **eMMC** | `11230000.mmc` | `54` GPT parts | `mtk_mmc.ko`, `cqhci.ko` | — | `mtk-mmc.ko` (0 bad CRC) | `YES` | `stage1` + `ext4` | `YES` (`vda`) | `BLOCKED / UNKNOWN` |
| **Display** | Panel, res, 90 Hz | `1200×1920@90Hz` | `mediatek_drm.ko` | — | `mediatek-drm.ko` (0 bad) | `YES` | Wayland deferred | `NO` | `BLOCKED / UNKNOWN` |
| **Touchscreen** | Novatek `NVT36523N` | `NVTCapacitiveTouchScreen` | `nvt_36523n.ko` | `novatek_ts_*.bin` | `nvt_36523n.ko` (0 bad) | `YES` | `libinput` | `NO` | `BLOCKED / UNKNOWN` |
| **Stylus** | Input interface | `lenovo-stylus` | `nvt_36523n.ko` | `novatek_ts_*.bin` | `nvt_36523n.ko` | `YES` | `evdev`/`libinput` | `NO` | `BLOCKED / UNKNOWN` |
| **GPU** | Mali-G52 MC2 | `Mali-G52 MC2` | `mali_kbase_mt6768_r49.ko` | — | `mali_kbase` (0 bad) / `panfrost` | `YES` | `modules-load.d` | `NO` | `BLOCKED / UNKNOWN` |
| **Wi-Fi** | MediaTek CONNSYS | `18000000.wifi` (`wlan0`) | `wlan_drv_gen4m_6768.ko` + `wmt_drv.ko` | `WIFI_RAM_CODE_soc1_0_1a_1.bin` | `wlan_drv_gen4m_6768.ko` (0 bad) | `YES` | `modules-load.d` | `NO` | `BLOCKED / UNKNOWN` |
| **Bluetooth** | Controller & FW | CONNSYS `soc1_0` | `bt_drv_connac1x.ko` | `soc1_0_ram_bt_1a_1_hdr.bin` | `bt_drv_connac1x.ko` (0 bad) | `YES` | `modules-load.d` | `NO` | `BLOCKED / UNKNOWN` |
| **USB-C** | Controller, OTG, NCM | `musb-hdrc` (`dual`, `high-speed`) | `musb_hdrc.ko` | — | `musb_hdrc.ko` + ConfigFS NCM | `YES` | `tb330fu-usb-ncm` + `10-usb-ncm.network` | `NO` | `BLOCKED / UNKNOWN` |
| **Audio** | Codec, routing, speakers | `mt6768-mt6358` + 4× `aw883xx` | `snd_soc_mt6768_afe.ko`, `aw883xx` | `aw883xx_acf.bin` | `snd-soc-mt6768-afe.ko` (0 bad) | `YES` | `modules-load.d` | `NO` | `BLOCKED / UNKNOWN` |
| **Battery** | Charging & reporting | `7-0055` (`~7040 mAh`), `7-006a` (`mt6370`) | `mt6358_battery.ko`, `mt6370_charger.ko` | — | Both `0` bad CRC | `YES` | `sysfs` | `NO` | `BLOCKED / UNKNOWN` |
| **Thermal** | Temps & throttling | MT6768 zones | `MTK_INTERNAL_SPM.ko` | — | Vendor `.ko` | `YES` | `sysfs` | `NO` | `BLOCKED / UNKNOWN` |
| **Sensors** | 18 sensors | MTK `hf_manager` | `scp.ko` + `hf_manager` | — | **Proprietary SCP** | `NO` | Deferred | `NO` | `BLOCKED / UNKNOWN` |
| **Cameras** | 2 CSI cameras | Rear + Front | `ccu_isp4.ko` + CamHAL3 | `lib3a.ccu` | **Proprietary CamHAL3** | `NO` | Deferred | `NO` | `BLOCKED / UNKNOWN` |
