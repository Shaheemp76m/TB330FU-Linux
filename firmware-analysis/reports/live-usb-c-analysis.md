# Live USB-C Controller & Gadget Networking Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `NOT TESTED ON PHYSICAL LINUX`

- **Live Hardware & UDC (`/sys/class/udc/`, `/sys/bus/platform/devices/`):**
  - UDC: **`musb-hdrc`** (`../../devices/platform/mt_usb/musb-hdrc/udc/musb-hdrc`)
  - Platform devices: `11200000.usb0` (`mt_usb`), `11cc0000.usb-phy`, `extcon_usb`
  - Loaded modules: `musb_hdrc.ko`, `musb_main.ko`, `musb_boost.ko`, `phy_generic.ko` (`USB 2.0` OTG only; no USB 3.0 / DisplayPort Alt-Mode).
  - `/sys/class/android_usb/`: `PERMISSION DENIED` via unprivileged ADB.
- **Linux USB-C Gadget Feasibility (`PROPOSED` / `NOT TESTED ON PHYSICAL LINUX`):**
  - `kernel/stock.config` + `tb330fu-arch.fragment` includes ConfigFS gadget (`CONFIG_USB_CONFIGFS=y`, `CONFIG_USB_CONFIGFS_NCM=y`, `CONFIG_USB_CONFIGFS_RNDIS=y`) and our Arch ARM rootfs ships `tb330fu-usb-ncm.service` (`/usr/libexec/tb330fu-usb-ncm`).
  - Binding `musb-hdrc` UDC and `extcon_usb` role switching on the real `TB330FU` requires physical hardware testing.
