# `tb330fu-devd` Provenance

- **Upstream Source:** [`feliksyasnopolski/nevedoma-zverushka`](https://github.com/feliksyasnopolski/nevedoma-zverushka) (`src/devd/` and `systemd/tb330fu-devd.service`)
- **License:** `GPL-3.0-or-later`
- **Role:** Userspace `/dev` node lifecycle manager (`NETLINK_KOBJECT_UEVENT` + `/sys/dev/{char,block}` coldboot + `/dev/block/by-name/*` aliases + sysfs `FIRMWARE` loader), required because the stock Android 15 GKI `6.6.118` kernel is built without `CONFIG_DEVTMPFS`.
