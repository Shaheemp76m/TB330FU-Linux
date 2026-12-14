# TB330FU Kernel & Vendor Driver Integration Matrix (Stage 15B-B / C / E)

**Status:** `VERIFIED ON HOST` (`scripts/audit-driver-integration.py`, `0` CRC mismatches across `16,382` kernel + `4,541` module exports) / `NOT TESTED ON PHYSICAL LINUX`

| Driver (`.ko`) | Location | Imports / Bad | Firmware Blobs (`fw_ok`) | Subsystem & Integration Plan |
|---|---|---|---|---|
| `mtk-mmc.ko` | `vendor_ramdisk00` | `144` / `0` | — (`True`) | eMMC (`11230000.mmc`) + SD (`11240000.mmc`); loaded in `stage1` `modules.load` |
| `musb_hdrc.ko` | `vendor_ramdisk00` | `213` / `0` | — (`True`) | USB-C OTG / UDC (`musb-hdrc`); ConfigFS NCM built-in (`CONFIG_USB_CONFIGFS_NCM=y`) |
| `mediatek-drm.ko` | `vendor_ramdisk00` | `575` / `0` | — (`True`) | `1200×1920@90Hz` DSI KMS display |
| `nvt_36523n.ko` | `vendor_ramdisk00`, `vendor_dlkm` | `111` / `0` | `novatek_ts_fw.bin`, `novatek_ts_mp.bin` (`True`) | `NVTCapacitiveTouchScreen` + `lenovo-stylus` |
| `wlan_drv_gen4m_6768.ko` | `vendor_dlkm` | `355` / `0` | `WIFI_RAM_CODE_soc1_0_1a_1.bin`, `wifi.cfg` (`True`) | CONNSYS Wi-Fi (`wlan0`), loaded via `/etc/modules-load.d/tb330fu.conf` |
| `bt_drv_connac1x.ko` | `vendor_dlkm` | `99` / `0` | `soc1_0_ram_bt_1a_1_hdr.bin`, `BT_FW.cfg` (`True`) | CONNSYS Bluetooth (`BlueZ`) |
| `snd-soc-mt6768-afe.ko` | `vendor_dlkm` | `108` / `0` | `aw883xx_acf.bin` (`aw883xx`) (`True`) | ASoC AFE + `mt6768-mt6358` + 4× `aw883xx` + `mt6358-accdet` |
| `mtk-pmic-wrap.ko` | `vendor_ramdisk00` | `39` / `0` | — (`True`) | PMIC wrapper bus (early boot) |
| `mt6358_battery.ko` | `vendor_ramdisk00` | `104` / `0` | — (`True`) | Fuel gauge (`7-0055`) |
| `mt6370-charger.ko` | `vendor_ramdisk00` | `83` / `0` | — (`True`) | USB-C charger (`7-006a`) |
| `mali_kbase_mt6768_r49.ko` | `vendor_dlkm` | `401` / `0` | — (`True`) | Mali-G52 MC2 vendor driver (or `panfrost` later; never mix Mali/Panfrost userspace) |
