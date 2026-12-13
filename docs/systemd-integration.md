# TB330FU-Linux `systemd` Integration & Service Architecture (Stage 11D)

**Status:** `VERIFIED IN QEMU` (`tests/qemu-archarm-test.sh`, `tests/test-firstboot.sh`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. PID 1 Handover & Runtime Requirements

- `/sbin/init` resolves to `/usr/lib/systemd/systemd` (`systemd 262.2-1`, Arch Linux ARM `aarch64`).
- `build/tb330fu-kernel/` enables `CONFIG_FHANDLE=y`, `CONFIG_POSIX_MQUEUE=y`, `CONFIG_IPC_NS=y`, `CONFIG_USER_NS=y`, `CONFIG_PID_NS=y`, `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_TMPFS_XATTR=y`, `CONFIG_AUTOFS_FS=y`, and `CONFIG_DEVTMPFS=y` while keeping ABI-breaking `CONFIG_SYSVIPC`, `CONFIG_CGROUP_PIDS`, and `CONFIG_CGROUP_DEVICE` disabled.

## 2. Service Classification

| Service | Classification | Behavior on Failure / Absence |
|---|---|---|
| `systemd-journald.service` | Critical | Persistent logs under `/var/log/journal` |
| `systemd-udevd.service` | Critical | Device node & uevent management |
| `systemd-logind.service` | Critical | Session & seat management |
| `serial-getty@ttyAMA0.service` | Critical (terminal-first) | Local interactive login (`tb330fu`) independent of network/GUI |
| `tb330fu-firstboot.service` | Critical (once) | Generates `/etc/ssh/ssh_host_ed25519_key`, touches `/var/lib/tb330fu/initialized` |
| `systemd-networkd.service` | Network | DHCP on `en* eth*` (`20-wired.network`); absence does not block local login |
| `sshd.service` | Remote Admin | `PermitRootLogin no`, non-root `tb330fu` + `sudo` |
| `tb330fu-devd.service` | Diagnostic | Hardware event daemon |
| `tb330fu-zram.service` | Optional | Compressed swap for 4 GiB RAM |
| `tb330fu-usb-ncm.service` | Optional (physical) | USB-C gadget NCM (`NOT TESTED ON PHYSICAL DEVICE`) |
| `systemd-coredump*` | Masked | Masked (`/dev/null`) when minimal kernel lacks `CONFIG_COREDUMP` |
