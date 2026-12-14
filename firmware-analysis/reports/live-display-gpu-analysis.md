# Live Display & GPU Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `NOT TESTED ON PHYSICAL LINUX`

- **Display (`dumpsys display` / `SurfaceFlinger`):**
  - Built-in Screen (`"MTKDEV"`, HWC display 0): **`1200×1920`** @ **`90.00 Hz`**, **`206.76` DPI** (`ROTATION_90` default landscape projection).
  - `/sys/class/backlight/` and `/sys/class/drm/` entries readable; display driven by `mediatek_drm.ko` + `drm_display_helper.ko` + `mtk_panel_ext.ko` (`hx83102j` / `nt36523n` DSI panel in DT).
- **GPU (`dumpsys SurfaceFlinger` / `/proc/modules`):**
  - **Hardware:** `ARM, Mali-G52 MC2`, `OpenGL ES 3.2 v1.r49p1-03bet0`, `ro.hardware.vulkan=mali`.
  - **Stock Driver:** Proprietary `mali_kbase_mt6768_r49.ko` + `mali_mgm_mt6768_r49.ko` + `ged.ko` + `mtk_gpufreq_wrapper_legacy.ko`.
  - **Linux Implication:** Upstream `panfrost.ko` (`6.6.118` compile-verified in Stage 9) targets Mali-G52 (`Bifrost`), **NOT TESTED ON PHYSICAL LINUX**; requires MediaTek `mediatek-drm` KMS + Mali power/clock/DVFS (`mtk_gpufreq` / `scpsys`) integration.
