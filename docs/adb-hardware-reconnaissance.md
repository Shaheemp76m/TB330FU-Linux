# TB330FU Live Wireless ADB Hardware Reconnaissance Summary (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (strictly read-only; serial/IP/MAC/credentials redacted; raw logs gitignored in `firmware-analysis/android-live/`)

- **Connection:** Wireless ADB (`adb version 1.0.41 / 37.0.0p1-android-tools`), **no** root/remount/push/flash commands executed.
- **Confirmed Exact Hardware on This Unit:**
  - **SoC / RAM:** `MT8786V/N` (`6×A55 + 2×A75`), `3,905,668 kB` RAM.
  - **Display / GPU:** `1200×1920` @ `90.00 Hz` (`206.76` DPI), `Mali-G52 MC2` (`OpenGL ES 3.2 v1.r49p1-03bet0`, `ro.hardware.vulkan=mali`).
  - **Touch / Stylus / Input:** `NVTCapacitiveTouchScreen` (`nvt_36523n.ko`), `lenovo-stylus`, `hall_irq`, `mt6768-mt6358 Headset Jack`, `mtk-pmic-keys`, `mtk-kpd`.
  - **USB-C UDC:** `musb-hdrc` (`11200000.usb0`, `USB 2.0` OTG).
  - **Wi-Fi / BT:** `wlan0` (`18000000.wifi`, `wlan_drv_gen4m_6768.ko` + `wmt_drv.ko` + `bt_drv_connac1x.ko`).
  - **Audio / Power:** `mt6768_mt6358.ko` + `snd_soc_aw883xx.ko`; `battery` (`7-0055`, ~`7040 mAh`) + `mt6370` charger (`7-006a`).
  - **Proprietary Deferred:** 2 cameras (`ccu_isp4`) + 18 sensors (`hf_manager` / `scp`).
- **Full Reports:** See `firmware-analysis/reports/live-*.md` and [tb330fu-linux-hardware-compatibility-matrix.md](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/reports/tb330fu-linux-hardware-compatibility-matrix.md).
