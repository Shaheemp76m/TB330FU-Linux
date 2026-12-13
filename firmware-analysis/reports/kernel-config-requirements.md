# TB330FU Kernel Configuration Requirements (`kernel/stock.config` Audit — Stage 8B — Priority 8)

**Status:** `VERIFIED FROM FIRMWARE` (`kernel/stock.config` verified identical to `boot.img` `IKCONFIG`)  
**Comparison Target:** `upstream/tb330fu-ubuntu/kernel-config/tb330fu.config` (`23` verified deltas) & QEMU `systemd` requirements (`262.2-1-arch`)

---

## 1. Critical Finding: Stock `boot.img` Lacks Required `systemd` & Linux Options

Direct inspection of `kernel/stock.config` proves that stock Android `boot.img` (`6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`) ships with:

- `# CONFIG_DEVTMPFS is not set` (forces reliance on user-space `/dev` node managers like `tb330fu-devd`)
- `# CONFIG_FHANDLE is not set` (**breaks modern `systemd` / `systemd-udevd` `name_to_handle_at()`**)
- `# CONFIG_POSIX_MQUEUE is not set` (`mqueue` mount in `systemd`)
- `# CONFIG_PID_NS is not set`, `# CONFIG_IPC_NS is not set`, `# CONFIG_USER_NS is not set` (systemd sandboxing & namespaces)
- `# CONFIG_TMPFS_POSIX_ACL is not set`, `# CONFIG_TMPFS_XATTR is not set` (`systemd-tmpfiles` / `systemd-logind` `/run` & `/dev/shm` ACLs)
- `# CONFIG_CRYPTO_USER_API_HASH is not set`, `# CONFIG_CRYPTO_USER_API_SKCIPHER is not set`, `# CONFIG_CRYPTO_USER_API_AEAD is not set` (`iwd` / `wpa_supplicant` / userspace crypto)
- `# CONFIG_BT_BNEP is not set`, `# CONFIG_BT_HCIBTUSB is not set`, `# CONFIG_BT_HCIVHCI is not set` (Bluetooth BlueZ / virtual `hci_vhci`)
- `# CONFIG_TRIM_UNUSED_KSYMS` (`CONFIG_TRIM_UNUSED_KSYMS=y` in `boot.img` trims exports to `8,961` vs `16,163` in `boot-debug.img`)

---

## 2. Recommended `TB330FU` Kernel Configuration Fragment (`PROPOSED`)

Preserve `kernel/stock.config` base KMI layout (`CONFIG_MODVERSIONS=y`, `CONFIG_CFI_CLANG=y`, ARM64 `4K` pages) and apply a minimal Arch Linux ARM fragment validated against `tb330fu-ubuntu/kernel-config/tb330fu.config` + our `systemd 262.2` QEMU tests:

| Kconfig Option | Stock Value | Proposed Value | Reason & Dependency | Build Form |
|---|---|---|---|---|
| `CONFIG_FHANDLE` | `n` | `y` | Required by `systemd` / `udev` | Built-in (`=y`) |
| `CONFIG_POSIX_MQUEUE` | `n` | `y` | Required by `systemd` `dev-mqueue.mount` | Built-in (`=y`) |
| `CONFIG_TMPFS_POSIX_ACL` & `CONFIG_TMPFS_XATTR` | `n` | `y` | Required by `systemd-logind` / `/run` ACLs | Built-in (`=y`) |
| `CONFIG_PID_NS`, `CONFIG_IPC_NS`, `CONFIG_USER_NS` | `n` | `y` | `systemd` service sandboxing & containers | Built-in (`=y`) |
| `CONFIG_DEVTMPFS` & `CONFIG_DEVTMPFS_MOUNT` | `n` | `y` | Optional convenience (check CRC impact first; keep `tb330fu-devd` regardless) | Built-in (`=y`) |
| `CONFIG_PACKET` | `y` | `y` | Already `=y` in stock (`AF_PACKET` for DHCP) | Built-in (`=y`) |
| `CONFIG_CRYPTO_USER_API_{HASH,SKCIPHER,AEAD,RNG}` | `n` | `y` | Required for `iwd` / `cryptsetup` | Built-in (`=y`) |
| `CONFIG_BT_BNEP`, `CONFIG_BT_HCIBTUSB`, `CONFIG_BT_HCIVHCI` | `n` | `m` | BlueZ / USB BT / HCI shim support | Module (`=m`) |
| `CONFIG_DMABUF_HEAPS_SYSTEM` | `n` | `y` | DMA-BUF userspace allocation | Built-in (`=y`) |
| `CONFIG_USB_CONFIGFS_NCM` | `y` | `y` | Already `=y` in stock (`usb0` gadget SSH) | Built-in (`=y`) |

---

## 3. ABI / CRC Verification Rule Before Future Physical Builds

Before any self-compiled `6.6.118` kernel is paired with stock MediaTek `.ko` modules:
1. Run `crc-compare` against `firmware-analysis/extracted/kernel-data/boot/Module.symvers` (`8,961` symbols) and `boot-debug/Module.symvers` (`16,163` symbols) to verify **0 CRC drift** on all `344` vendor `.ko` imports.
2. Verify `kCFI` type-hash consistency if loading out-of-tree callbacks (`CONFIG_CFI_CLANG=y`).
3. Keep `scripts/build-qemu-kernel.sh` completely separate (`build/qemu-kernel/`) so QEMU testing remains reproducible.
