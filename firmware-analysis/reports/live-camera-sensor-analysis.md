# Live Camera & Sensor Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `NOT TESTED ON PHYSICAL LINUX`

- **Cameras (`dumpsys media.camera`):**
  - `Number of camera devices: 2` (`Device 0` rear, `Device 1` front).
  - Driven by proprietary MediaTek ISP/CSI (`ccu_isp4.ko` + `lib3a.ccu` + Android Camera2/CamHAL3). **Not** standard UVC/mainline V4L2 — deferred from initial terminal-first Linux milestones.
- **Sensors (`dumpsys sensorservice`):**
  - **18 hardware/fused sensors** (`ACCELEROMETER`, `ORIENTATION`, `GYROSCOPE`, `LIGHT`, `GRAVITY`, `LINEARACCEL`, `ROTATION_VECTOR`, `GAME_ROTATION_VECTOR`, `UNCALI_GYRO`, `SIGNIFICANT_MOTION`, etc.) routed through MediaTek `hf_manager` + `scp.ko` (System Companion Processor).
  - Linux IIO (`iio-sensor-proxy`) will not see these sensors unless MediaTek `hf_manager` or SCP IIO bridge is adapted (`NOT TESTED ON PHYSICAL LINUX`).
