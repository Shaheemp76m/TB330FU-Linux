# Hardware Compatibility Matrix — Lenovo Tab M11 (TB330FU)

**Status:** `NOT TESTED` on our target hardware.
Community column reflects `VERIFIED` documentation claims from upstream repositories, which remain `UNVERIFIED` on our specific unit until Phase 6 testing.

| Subsystem | Our Project Status | `nevedoma-zverushka` (Upstream Docs) | `tb330fu-ubuntu` (Upstream Docs) | Notes / Key Mechanism |
|---|---|---|---|---|
| **Boot (internal eMMC)** | `NOT TESTED` | Reported working | Reported working | Custom `vendor_boot` v4 `stage1` -> `mmcblk0p52` |
| **Display** | `NOT TESTED` | Reported working (`mediatek_drm`) | Reported working (`simpledrm` 90 Hz) | `mediatek_drm` enables proper DPMS/suspend; `simpledrm` is simpler fallback |
| **GPU (Mali-G52 MC2)** | `NOT TESTED` | Reported working (Panfrost) | Reported working (Panfrost) | `13040000.mali` + `mtk_gpufreq_wrapper_legacy` -> Mesa Panfrost |
| **Touchscreen** | `NOT TESTED` | Reported working | Reported working (`uinput` proxy) | Standard Linux input / udev |
| **Stylus** | `NOT TESTED` | Reported working | `UNKNOWN` | Needs TB330FU udev/hwdb policy |
| **Wi-Fi** | `NOT TESTED` | Reported working (mixed ownership) | Reported working (`tb330fu-conn` Python WMT) | MT6768 CONNSYS firmware required |
| **Bluetooth** | `NOT TESTED` | Reported working (AIDL -> HCI bridge, manual start) | Reported working (`tb330fu-conn`) | `hci0` + BlueZ |
| **Audio** | `NOT TESTED` | Reported working (ALSA/UCM2 + PipeWire) | Broken (`spmstub` stand-in only) | `nevedoma-zverushka` UCM2 + vendor audio path |
| **USB (Gadget / OTG)** | `NOT TESTED` | Reported working (NCM gadget `usb0`) | Reported working (NCM + serial + OTG host) | Configfs gadget; USB-C video out `UNKNOWN` |
| **Battery / Charging** | `NOT TESTED` | Charger mode partial (no unplug transition) | Battery reporting working | Needs `atag,boot` `0x8` handling |
| **CPUFreq / Thermals** | `NOT TESTED` | `UNKNOWN` | CPUFreq working (`cpufreq_v2`); SoC temp broken | SSPM + `CPU_DVFS` |
| **Sensors / Rotation** | `NOT TESTED` | Reported working (HAL -> IIO -> `iio-sensor-proxy`) | Broken / not done | Accel, gyro, light |
| **Suspend / Resume** | `NOT TESTED` | Reported working (DPMS preflight) | Broken / not done | Must release `disp_crtc0_wakelock` |
| **Cameras** | `NOT TESTED` | Reported working (Camera3 -> V4L2) | Broken / not done | Rear via daemon/v4l2loopback; front via V4L2 |
| **GNSS** | `NOT TESTED` | Not integrated / `UNVERIFIED` | `UNKNOWN` | Low priority |
