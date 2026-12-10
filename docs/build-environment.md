# Build Environment Setup — Arch Linux Host

**Status:** Phase 2 initialized (`VERIFIED` host baseline; external cross-tools pending installation with user approval)

## Host Baseline

- **OS:** Arch Linux (`x86_64`), kernel `7.3.7-zen1-1-zen`
- **CPU / RAM:** Intel Celeron N3060 (2 cores @ 1.60 GHz), `3.7 GiB` RAM + `1.9 GiB` swap
- **Free Disk:** `42 GiB` on `/dev/sda6`
- **QEMU AArch64:** `qemu-aarch64` `11.1.4` and `qemu-system-aarch64` installed and verified.

## Required Arch Packages (With Justification)

| Package | Purpose | Status |
|---|---|---|
| `aarch64-linux-gnu-gcc` (`16.2.0-1`) | Cross-compile native AArch64 glibc userspace helpers and static `stage1` `init.c` | `VERIFIED` (`/usr/bin/aarch64-linux-gnu-gcc`) |
| `pahole` (`1:1.32-1`) | Generate/inspect split BTF (`.BTF`) for kernel modules (`CONFIG_DEBUG_INFO_BTF_MODULES=y`) | `VERIFIED` (`/usr/bin/pahole`) |
| `cpio` (`2.15-3`) | Create reproducible `newc` CPIO archives for `vendor_boot` ramdisk fragments | `VERIFIED` (`/usr/bin/cpio`) |
| `lz4` (`1:1.11.1-1`) / `zstd` (`1.6.0-1`) | Ramdisk/module compression (`vendor_boot` uses `lz4_legacy` via `magiskboot` or compatible packer) | `VERIFIED` (`/usr/bin/lz4`, `/usr/bin/zstd`) |
| `bc` | Required by Linux Kbuild (`include/generated/timeconst.h`) | `VERIFIED` (`/usr/bin/bc`) |
| `bpf` (`bpftool`) | Validate split-BTF module compatibility against base `vmlinux` BTF | `VERIFIED` (`/usr/bin/bpftool`) |

To install the missing Arch packages when ready:

```bash
sudo pacman -S --needed aarch64-linux-gnu-gcc bc bpf
```

## External Android Toolchain (Kernel & Modules)

Stock kernel config ([kernel/stock.config](file:///home/ross/projects/TB330FU-Linux/kernel/stock.config)) confirms `CONFIG_CFI_CLANG=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SIG=y`, and `CONFIG_DEBUG_INFO_BTF_MODULES=y`.
Both upstream TB330FU projects require **Android Clang `r510928`** (LLVM 18, `ARCH=arm64 LLVM_IAS=1`) rather than host GCC or host Clang so that kCFI type hashes, symbol CRCs, and split-BTF match the Android 15 GKI kernel (`6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`).

## Workspace Layout

- `build/` — Local intermediate build artifacts (gitignored)
- `kernel/` — Kernel configuration (`stock.config`), patches, and build scripts
- `scripts/` — Reproducible host checks (`check-host.sh`) and build automation
- `docs/` — Engineering documentation
