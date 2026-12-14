# Live Device Tree & Platform Bus Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` & `VERIFIED FROM STOCK FIRMWARE`

- `/proc/device-tree/` & `/sys/firmware/devicetree/base/`: `847` directory entries visible (`PERMISSION DENIED` on individual property reads under SELinux unprivileged shell, e.g. `-????????? #address-cells`).
- `/sys/bus/platform/devices/`: `487` entries readable, confirming live platform instances:
  - `11200000.usb0` -> `mt_usb` / `musb-hdrc` + `11cc0000.usb-phy` + `extcon_usb`
  - `18000000.wifi` (`wlan0`)
  - `11004000.i2c` (`7-0055` battery, `7-006a` charger)
- Full FDT property/compatible analysis (`548` DT/DTBO nodes) is already verified from stock `vendor_boot/dtb.dts` + `dtbo` in [device-tree-deep-analysis.md](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/reports/device-tree-deep-analysis.md).
