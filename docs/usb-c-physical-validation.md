# TB330FU USB-C Networking & Physical Validation (Stage 23)

**Status:**
- **Physical USB-NCM (`1d6b:0104` / `cdc_ncm` → `enp0s20u2`):** `VERIFIED ON HARDWARE` (`ping 192.168.7.2` 0% loss, `2.18–3.98 ms` RTT; `192.168.7.2:22` SSH `OPEN`)
- **Host NetworkManager profile (`tb330fu-usb`):** `VERIFIED ON HARDWARE` (`192.168.7.1/24`, `ipv4.never-default=yes`, `wlan0` default route preserved)
- **Rootfs overlay deterministic MAC + `sshd` hardening:** `VERIFIED ON HOST` (pending next rootfs update / SSH key install)

## Root Cause of Earlier IPv4-less `enp0s20u2`
1. The tablet configures static `192.168.7.2/24` on `usb0` via `tb330fu-usb-ncm` + `systemd-networkd` ([10-usb-ncm.network](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/network/10-usb-ncm.network)), with no DHCP server.
2. The Arch Linux host runs `NetworkManager`, so `cdc_ncm` (`enp0s20u2`) stayed `disconnected` with only IPv6 link-local until assigned static `192.168.7.1/24` with `ipv4.never-default yes`.
3. `tb330fu-usb-ncm` previously omitted fixed `dev_addr`/`host_addr` MACs, causing random MACs across reboots.

## Configuration
- **Tablet (`systemd-networkd`):** `Name=usb*`, `Address=192.168.7.2/24`, `ConfigureWithoutCarrier=yes`, `IgnoreCarrierLoss=yes`.
- **Tablet Gadget ([tb330fu-usb-ncm](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-usb-ncm)):** Fixed MACs (`dev_addr=02:33:0f:00:00:02`, `host_addr=02:33:0f:00:00:01`) and idempotent re-bind.
- **Tablet SSH ([10-tb330fu.conf](file:///home/ross/projects/TB330FU-Linux/rootfs/overlay/etc/ssh/sshd_config.d/10-tb330fu.conf)):** `ListenAddress 192.168.7.2`, `PermitRootLogin no`, `PubkeyAuthentication yes`, ordered after `tb330fu-usb-ncm.service` and `systemd-networkd.service`.
- **Host Setup:** Run `./scripts/setup-host-usb-ncm.sh` (or `nmcli` with `ipv4.method manual`, `ipv4.addresses 192.168.7.1/24`, `ipv4.never-default yes`).
- **Diagnostics:** Run `./scripts/diag-usb-ncm.sh` (read-only).
