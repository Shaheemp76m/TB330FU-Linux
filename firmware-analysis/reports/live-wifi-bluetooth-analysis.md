# Live Wi-Fi & Bluetooth Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (MACs/SSIDs/IPs redacted) / `NOT TESTED ON PHYSICAL LINUX`

- **Wi-Fi (`ip link` / `/sys/class/net/` / `/proc/modules`):**
  - Interface: `wlan0 -> ../../devices/platform/18000000.wifi/net/wlan0` (`p2p0`, `p2p1` virtual).
  - Loaded drivers: `wlan_drv_gen4m_6768.ko` (`3,440,640` B), `wmt_chrdev_wifi.ko`, `wmt_drv.ko` (`1,335,296` B), `cfg80211.ko`.
  - Firmware blobs (`/vendor/firmware/`): `WIFI_RAM_CODE_soc1_0_1a_1.bin`, `soc1_0_ram_wifi_1a_1_hdr.bin`, `soc1_0_ram_mcu_1a_1_hdr.bin`, `soc1_0_patch_mcu_1a_1_hdr.bin`, `wifi.cfg`, `txpowerctrl.cfg`, `WMT_SOC.cfg`.
- **Bluetooth (`/proc/modules`):**
  - Loaded drivers: `bt_drv_connac1x.ko`, `btif_drv.ko`, `bluetooth.ko`, `rfkill.ko` (CONNSYS `mt6631`/`soc1_0` transport, **not** USB/SDIO).
  - Firmware blobs: `soc1_0_ram_bt_1a_1_hdr.bin`, `BT_FW.cfg`.
- **Linux Implication:** Both Wi-Fi and BT depend on MediaTek CONNSYS (`wmt_drv.ko` + `stp_chrdev` / `wlan_drv_gen4m_6768.ko` + `bt_drv_connac1x.ko`) rather than upstream `mt76`/`ath` drivers, requiring `/lib/firmware/` blobs and WMT initialization (`NOT TESTED ON PHYSICAL LINUX`).
