# TB330FU Stock Kernel & `vendor_ramdisk00` Module Forensics (Stage 8b)

**Status:** `VERIFIED` (read-only inspection of `firmware-analysis/extracted/`)  
**Firmware Build:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (`S2003138_261010_ROW`)

---

## 1. Stock Kernel & Module ABI

- **Kernel Image (`boot/kernel`):** `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k` (Android 15 GKI, Clang `r510928`)
- **Vendor Module `vermagic` (`clk-mt6768.ko`):**
  `6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64`
- **Implications:**
  - Stock MediaTek vendor `.ko` modules are built with `CONFIG_MODVERSIONS=y` and Android GKI ABI/BTF.
  - Custom modules (e.g., `panfrost.ko`) or a custom `TB330FU` kernel must either match the stock GKI `Module.symvers`/BTF or replace the kernel + all required MediaTek drivers cleanly.

## 2. `vendor_ramdisk00` Early-Boot Modules (`171` `.ko` files)

Key subsystems present in `vendor_ramdisk00/lib/modules/`:

- **SoC / Clocks / Pinctrl / Bus:** `clk-common.ko`, `clk-mt6768.ko`, `clk-mt6768-pg.ko`, `pinctrl-mtk-v2.ko`, `pinctrl-mt6768.ko`, `i2c-mt65xx.ko`, `mtk-scpsys.ko`, `mtk-scpsys-mt6768.ko`, `timer-mediatek.ko`, `mtk_wdt.ko`, `nvmem_mtk-devinfo.ko`, `mtk-socinfo.ko`
- **Storage (eMMC / SD):** `mtk-mmc.ko`, `mtk-mmc-wp.ko`, `mtk-mmc-dbg.ko`
- **Display / DRM:** `mediatek-drm.ko`, `drm_display_helper.ko`, `drm_dma_helper.ko`, `mtk_panel_ext.ko`, `leds-mtk-disp.ko`, `pwm-mtk-disp.ko`, `mtk_disp_notify.ko`
- **USB (MUSB):** `musb_hdrc.ko`, `musb_main.ko`, `extcon-mtk-usb.ko`, `hq_usbnet.ko`, `usb_meta.ko`
- **PMIC / Battery / Charging:** `mtk-pmic-wrap.ko`, `mtk-pmic-keys.ko`, `mt6358_battery.ko`, `mt6370-charger.ko`, `mtk_battery_manager.ko`, `mtk_charger_framework.ko`, `sc8989x_charger.ko`, `sgm415xx_charger.ko`

## 3. Next Forensics Step

- Inspect `firmware/image/vendor_dlkm.img` (EROFS, `LZ4_0PADDING`) to catalog stage-2 hardware modules (Mali-G52 GPU, touchscreen, Wi-Fi, Bluetooth, audio).
- Inspect `vendor_boot/dtb` (`MT6768`) and `dtbo.img` overlays for hardware nodes and `11240000.mmc` microSD dual-boot feasibility (Stage 12).
