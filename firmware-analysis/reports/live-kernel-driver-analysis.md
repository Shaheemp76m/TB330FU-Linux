# Live Kernel & Loaded Module Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` & `VERIFIED ON HOST` (`build/tb330fu-kernel/`)

- **Live `/proc/modules`:** **`390` loaded `.ko` modules** on the running `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` kernel.
- **`/proc/config.gz`:** `-r--r--r-- 1 root root 45709 /proc/config.gz` present (and already verified byte-identical to `kernel/stock.config`).
- **Cross-Reference with Our Build:**
  - Our CRC-preserving `build/tb330fu-kernel/arch/arm64/boot/Image` (`6.6.118-android15-8-g0393b5aebcd1-4k`) achieved **`0` broken/mismatched imports** across all `344` vendor `.ko` modules (`171` `vendor_ramdisk00` + `173` `vendor_dlkm`) + `rfkill.ko`/`libarc4.ko`, and all `346` modules + `26` `/lib/firmware/` blobs are now integrated into `build/archarm-rootfs.ext4`.
  - **Key Gap:** Runtime `modprobe` / `kCFI` / hardware probe on the tablet remains `NOT TESTED ON PHYSICAL LINUX`.
