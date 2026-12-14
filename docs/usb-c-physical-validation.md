# TB330FU USB-C Networking & Physical Validation Plan (Stage 15B-D)

**Status:** `VERIFIED ON HOST` (Kconfig + `tb330fu-usb-ncm` + `10-usb-ncm.network`) / `VERIFIED FROM LIVE ANDROID ADB` (physical USB-C cable enumeration & `musb-hdrc` `configured` `high-speed`) / `NOT TESTED ON PHYSICAL LINUX` (ConfigFS NCM under native Linux)

## Live Physical USB-C Observation (`2026-12-14`, Read-Only)
- **Host `lsusb`:** `ID 17ef:7e7d Lenovo TB330FU` (USB ADB active, wireless debugging off).
- **Tablet `/sys/class/udc/musb-hdrc/`:** `state=configured`, `current_speed=high-speed`, `maximum_speed=high-speed` (`480 Mbps` USB 2.0).
- **Tablet `dumpsys usb`:** `supported_modes=dual`, `current_mode=ufp`, `power_role=sink`, `data_role=device`.

- **Kernel Support (`build/tb330fu-kernel/.config`):** `CONFIG_USB_CONFIGFS=y`, `CONFIG_USB_CONFIGFS_NCM=y`, `CONFIG_USB_CONFIGFS_ECM=y`, `CONFIG_USB_F_NCM=y`; `musb_hdrc.ko` (`213` imports, `0` bad) + `musb_main.ko` in `vendor_ramdisk00`.
- **Userspace:** [tb330fu-usb-ncm](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-usb-ncm) + `tb330fu-usb-ncm.service` (`ConditionPathExistsGlob=/sys/class/udc/*`) + `/etc/systemd/network/10-usb-ncm.network` (`192.168.7.2/24`).
- **Physical Validation Steps (Once Native Linux Boots):**
  1. Connect USB-C cable between Arch laptop and `TB330FU`.
  2. Verify `lsusb` on host sees `1d6b:0104` (`TB330FU USB NCM`).
  3. Confirm `usb0` (`192.168.7.2/24`) on tablet and assign `192.168.7.1/24` on host.
  4. Test `ping 192.168.7.2`, `ssh tb330fu@192.168.7.2`, and `scp`/`sftp`.
