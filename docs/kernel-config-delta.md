# TB330FU Kernel Configuration Delta (`stock.config` vs `tb330fu-arch.fragment`)

**Status:** `VERIFIED` (`merge_config.sh -m` + `olddefconfig` + `modules_prepare` passed on `build/tb330fu-kernel/`)  
**Base Configuration:** [kernel/stock.config](file:///home/ross/projects/TB330FU-Linux/kernel/stock.config) (verified byte-for-byte identical to `boot.img` `IKCONFIG`, untouched)  
**Fragment File:** [kernel/tb330fu-arch.fragment](file:///home/ross/projects/TB330FU-Linux/kernel/tb330fu-arch.fragment)

---

## 1. Summary of Kconfig Changes (`build/tb330fu-kernel/config.delta`)

| Kconfig Option | Stock Value | TB330FU-Arch Value | Dependency Check & Rationale |
|---|---|---|---|
| `CONFIG_LOCALVERSION` | `"-4k"` | `"-android15-8-g0393b5aebcd1-4k"` | Matches `boot-debug.img` and all `344` vendor `.ko` `vermagic` strings (`LOCALVERSION_AUTO=n`). |
| `CONFIG_TRIM_UNUSED_KSYMS` | `y` (`abi_symbollist.raw`) | `n` | Exports full `vmlinux` symbol set (~16,163 symbols, matching `boot-debug.img`) without requiring external Google whitelist build scripts. |
| `CONFIG_FHANDLE` | `n` | `y` | **Required by `systemd` / `systemd-udevd`** (`name_to_handle_at()`). No Kconfig conflicts. |
| `CONFIG_POSIX_MQUEUE` (+ `_SYSCTL`) | `n` | `y` | **Required by `systemd`** (`dev-mqueue.mount` & `IPC_NS`) without altering `struct task_struct` (avoids `SYSVIPC` ABI break). |
| `CONFIG_PID_NS` | `n` | `y` | **Required by `systemd`** (`PrivatePIDs=` / service isolation & containers). |
| `CONFIG_IPC_NS` | `n` | `y` | Enabled cleanly alongside `CONFIG_POSIX_MQUEUE=y`. |
| `CONFIG_USER_NS` | `n` | `y` | Required for unprivileged user namespaces (`systemd` sandboxing / Arch tooling). |
| `CONFIG_TMPFS_POSIX_ACL` | `n` | `y` | **Required by `systemd-logind`** & `systemd-tmpfiles` ACLs on `/run` and `/dev/shm`. |
| `CONFIG_TMPFS_XATTR` | `n` | `y` | **Required by `systemd`** extended attributes on tmpfs (`security.*`, `user.*`). |
| `CONFIG_AUTOFS_FS` | `n` | `y` | Used by `systemd` `.automount` units. |
| `CONFIG_DEVTMPFS` & `CONFIG_DEVTMPFS_MOUNT` | `n` | `y` | Standard Linux `/dev` node creation (`include/linux/device.h:1251` only prototypes `devtmpfs_mount()`, zero `struct device` ABI change; `tb330fu-devd` retained for MTK aliases). |
| `CONFIG_CRYPTO_USER_API_{HASH,SKCIPHER,RNG,AEAD}` | `n` | `y` | Required `AF_ALG` userspace crypto for `iwd`, `wpa_supplicant`, `bluetoothd`, `cryptsetup`. |
| `CONFIG_DMABUF_HEAPS_SYSTEM` | `n` | `y` | Standard DMA-BUF userspace system heap (`/dev/dma_heap/system`). |
| `CONFIG_BT_BNEP` (+ `MC_FILTER`, `PROTO_FILTER`) | `n` | `m` | Bluetooth PAN networking support (`BlueZ`). |
| `CONFIG_BT_HCIVHCI` | `n` | `m` | Virtual HCI (`/dev/vhci`) for `BlueZ` userspace/AIDL-to-HCI bridge testing. |
| `CONFIG_BT_HCIBTUSB` (+ `BT_INTEL`, `BT_RTL`) | `n` | `m` | External USB Bluetooth dongle support (cyberdeck peripherals). |
| `CONFIG_NETFILTER_XT_TARGET_CHECKSUM` & `MATCH_ADDRTYPE` | `n` | `y` | Standard netfilter/nftables firewall & container bridge helpers. |

---

## 2. Already Enabled in `kernel/stock.config` (Verified Present)

The following `systemd` and terminal-OS prerequisites are already `=y`/`=m` in `kernel/stock.config` and require no delta:
- `CONFIG_CGROUPS=y`, `CONFIG_MEMCG=y`, `CONFIG_CGROUP_BPF=y`
- `CONFIG_NAMESPACES=y`, `CONFIG_UTS_NS=y`, `CONFIG_NET_NS=y`
- `CONFIG_EPOLL=y`, `CONFIG_SIGNALFD=y`, `CONFIG_TIMERFD=y`, `CONFIG_EVENTFD=y`, `CONFIG_SHMEM=y`
- `CONFIG_INOTIFY_USER=y`, `CONFIG_SECCOMP=y`, `CONFIG_SECCOMP_FILTER=y`
- `CONFIG_EXT4_FS=y`, `CONFIG_EXT4_FS_POSIX_ACL=y`, `CONFIG_EXT4_FS_SECURITY=y`
- `CONFIG_PACKET=y`, `CONFIG_UNIX=y`, `CONFIG_INET=y`, `CONFIG_USB_CONFIGFS_NCM=y`, `CONFIG_ZRAM=m`
