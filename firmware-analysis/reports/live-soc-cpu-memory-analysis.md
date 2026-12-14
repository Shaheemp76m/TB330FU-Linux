# Live SoC, CPU, Memory & Kernel Version Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (`PERMISSION DENIED` on `/proc/cmdline`)

- **SoC (`VERIFIED FROM LIVE ANDROID ADB`):** MediaTek `MT8786V/N` (`mt6768` platform).
- **CPU Topology (`/proc/cpuinfo`):** `8` ARM64 processors (`aarch64`): `6×` Cortex-A55 (`CPU part: 0xd05`) + `2×` Cortex-A75 (`CPU part: 0xd0a`).
- **Memory (`/proc/meminfo`):** `MemTotal: 3,905,668 kB` (~`3.72 GiB` usable), `MemAvailable: 1,314,252 kB` under idle Android 15.
- **Running Kernel (`/proc/version`):** `Linux version 6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k (kleaf@build-host) ... #1 SMP PREEMPT Sat Jan  3 21:50:53 UTC 2026`.
- **`/proc/cmdline`:** `PERMISSION DENIED` via unprivileged ADB shell (verified instead from stock `vendor_boot` DTB `chosen/bootargs` in Stage 8B/12).
