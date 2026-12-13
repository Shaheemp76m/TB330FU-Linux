# TB330FU Android Hardware Initialization Analysis (Stage 8B — Priority 7)

**Status:** `VERIFIED FROM FIRMWARE` (analyzed `/vendor/etc/init/`, `/vendor/etc/vintf/manifest.xml`, and `vendor_ramdisk00`/`vendor_dlkm`)

---

## 1. Android Startup Layers & What Can Be Replaced in Arch Linux ARM

| Subsystem | Android Kernel Driver | Android Userspace / HAL (`vendor/etc/init/` & `vintf`) | Proprietary vs Replaceable | Standard Arch Linux ARM Replacement |
|---|---|---|---|---|
| **Device Nodes** | Kernel uevents (no `devtmpfs` in `stock.config`) | `ueventd` + `/vendor/ueventd.rc` | Replaceable (`devtmpfs` + `tb330fu-devd` + `udev`) | `CONFIG_DEVTMPFS=y` / `systemd-udevd` + `tb330fu-devd` |
| **Display** | `mediatek-drm.ko` + `mtk-mml.ko` | `android.hardware.graphics.composer@3.3-service`, `allocator-V2-service-mediatek`, `vendor.mediatek.hardware.pq_aidl` | SurfaceFlinger/Composer NOT needed for Linux DRM/KMS | Native DRM/KMS (`/dev/dri/card0`) + Wayland compositor |
| **GPU (`Mali-G52`)** | `mali_kbase_mt6768_r49.ko`, `ged.ko`, `mtk_gpufreq_wrapper_legacy.ko` | `arm.mali.platform-service.mediatek`, `gpuserv`, proprietary libGLES_mali | `mali_kbase` + Android Mali GLES replaced by open-source stack | Out-of-tree `panfrost.ko` + `gpu_sched.ko` (`/dev/dri/renderD128`) + Mesa Panfrost |
| **Audio** | `snd-soc-mt6768-afe.ko`, `snd-soc-mt6358.ko`, `mt6768-mt6358.ko`, `snd-soc-aw883xx.ko`, `mt6358-accdet.ko` | `android.hardware.audio.service-aidl.mediatek`, `audiocmdservice_atci` | Audio HAL/AudioFlinger NOT required (`nevedoma-zverushka` proved direct ALSA) | Native ALSA (`mt6768-mt6358`) + UCM2 + PipeWire + WirePlumber (`aw883xx_acf.bin` firmware retained) |
| **Wi-Fi** | `wmt_drv.ko`, `wmt_chrdev_wifi.ko`, `wlan_drv_gen4m_6768.ko`, `cfg80211.ko` | `wmt_loader`, `wmt_launcher -p /vendor/firmware/ -o 1`, `android.hardware.wifi-service-lazy` | Kernel `.ko` + FW blobs required; `wmt_loader`/`launcher` replaceable (`tb330fu-conn`) | Pure-Linux WMT launcher (`tb330fu-conn` Python/C) -> `wlan0` -> `iwd` / `NetworkManager` / `systemd-networkd` |
| **Bluetooth** | `bt_drv_connac1x.ko` (`/dev/stpbt`), `wmt_drv.ko` | `android.hardware.bluetooth-service-mediatek` (`IBluetoothHci/default`) | Two proven Linux options: AIDL bridge + `hci_shim` (`nevedoma-zverushka`) OR WMT `/dev/stpbt` -> `hci0` (`tb330fu-conn`) | BlueZ (`bluetooth.service` / `bluetoothctl`) on virtual `hci0` |
| **USB-C / Gadget** | `musb_hdrc.ko`, `phy-mtk-tphy.ko`, `aw35615_whole.ko` | `init.mt6768.usb.rc`, `android.hardware.usb-aidl-service.mediatek`, `adbd`, `mtp` | Completely replaceable via Linux `configfs` | `tb330fu-usb-ncm` (`configfs` NCM/ECM gadget `usb0`) + standard Type-C sysfs |
| **Battery / Power** | `mt6358_battery.ko`, `mt6370-charger.ko`, `sc8989x_charger.ko` | `fuelgauged`, `android.hardware.health-service` | Health HAL NOT required; `power_supply` sysfs exposed natively by `.ko`s | `UPower` / `systemd-logind` / `/sys/class/power_supply/*` |
| **Sensors / Camera** | `hf_manager.ko`, `*hub.ko`, `imgsensor`, `ccu_isp4.ko` | `android.hardware.sensors-service.multihal`, `camerahalserver` | Android HALs required unless bridged | Future native bridges (`tb330fu_iio` -> `iio-sensor-proxy`, V4L2 bridge) |
| **Security / TEE** | `isee.ko` (Beanpod TEE), `mcDrvModule.ko` | `keymaster@4.1-service.beanpod`, `gatekeeper-service.beanpod`, `microtrust.*` | Not required for Linux desktop/terminal boot | Standard Linux PAM / LUKS / OpenSSH / `gnupg` |
