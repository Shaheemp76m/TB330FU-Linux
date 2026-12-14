# Android HAL Dependency Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `INFERRED`

| Subsystem | Android HAL / Service (`lshal` / `service list`) | Replaceable on Native Arch Linux ARM? |
|---|---|---|
| **Graphics / Display** | SurfaceFlinger + MTK HWC + Mali userspace GLES/Vulkan (`r49p1`) | **Partially (`PROPOSED`):** `mediatek-drm` KMS + Wayland + Mesa (`panfrost` or `libhybris`? — target native `panfrost`, `NOT TESTED`) |
| **Audio** | Android AudioService + MTK AudioHAL | **Yes (kernel-dependent):** ALSA + ASoC (`mt6768_mt6358`, `aw883xx`) + PipeWire/WirePlumber |
| **Wi-Fi / BT** | `wificond` / Android Bluetooth HAL | **Yes (with blobs + WMT):** `wpa_supplicant`/`iwd` + `BlueZ` over `wlan_drv_gen4m_6768` / `bt_drv_connac1x` |
| **USB-C** | `UsbDeviceManager` / ConfigFS | **Yes:** `tb330fu-usb-ncm` + `systemd-networkd` + `sshd` |
| **Input / Touch** | Android `InputReader` | **Yes:** `libinput` on `NVTCapacitiveTouchScreen` (`nvt_36523n`), `lenovo-stylus`, `mtk-kpd`, `mtk-pmic-keys` |
| **Power / Thermal** | `BatteryService` / `PowerManager` / MTK thermal | **Yes:** `upower` + `systemd-logind` + `mt6358_battery` / `mt6370_charger` |
| **Camera** | Android Camera2 + `ICameraService` + MTK CamHAL3 (`ccu_isp4`) | **No (Proprietary HAL)** — requires major MediaTek ISP work; deferred |
| **Sensors** | `sensorservice` + MTK `hf_manager` (`scp`) | **No (Proprietary SCP hub)** — requires `hf_manager` -> IIO bridge; deferred |
| **Keymaster / TEE** | `android.hardware.keymaster@4.0/4.1`, `vendor.microtrust.hardware.thh@2.0` | **Not needed** for native Linux `ext4` (`userdata` reformatted without Android `inlinecrypt`) |
