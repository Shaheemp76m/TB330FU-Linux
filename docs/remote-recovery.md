# TB330FU-Linux Networking & Remote Recovery (Stage 11E)

**Status:** `VERIFIED IN QEMU` (`eth0` + `sshd`) / `NOT TESTED ON PHYSICAL DEVICE` (USB-C gadget `usb0`)

---

## 1. Environment Distinction

1. **QEMU Virtual Networking (`VERIFIED IN QEMU`):** `virtio-net-device` (`eth0` `10.0.2.15/24`) managed by `systemd-networkd` + `sshd` (`openssh 10.6p2-1`), forwarded on host `127.0.0.1:22222 -> :22`.
2. **Generic Linux USB Gadget (`PROPOSED`):** `usb_f_ncm` + `libcomposite` ConfigFS (`rootfs/overlay/usr/libexec/tb330fu-usb-ncm`, `tb330fu-usb-ncm.service`).
3. **TB330FU Physical USB-C (`NOT TESTED ON PHYSICAL DEVICE`):** Stock `vendor_ramdisk00` / `vendor_dlkm` uses MediaTek `musb_hdrc.ko` + `phy-mtk-tphy.ko` + `mt6370-charger.ko` (`11200000.usb0`, USB 2.0 only). Role switching and ConfigFS UDC binding require physical hardware validation.

## 2. Security & Recovery Independence

- `sshd_config` sets `PermitRootLogin no`; administration uses `tb330fu` + `sudo` (and SSH key auth when provisioned).
- **Local recovery never depends on networking:** verified in `tests/test-firstboot.sh` (`-nic none`), where local `systemd` PID 1 and `tb330fu` console login still function with zero network interfaces, and initramfs Emergency Recovery remains available on console before userspace starts.
