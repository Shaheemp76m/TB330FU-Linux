# TB330FU Kernel Build & Verification Strategy (Phase 3B)

**Status:** `VERIFIED` (Kconfig preparation, `Image` compilation, & offline ABI check passed)  
**Target Host:** Arch Linux `x86_64`, Intel Celeron N3060 (2 cores), ~3.7 GiB RAM

---

## 1. Strict Workspace Separation

| Purpose | Config / Fragment | Output Directory | Build Script |
|---|---|---|---|
| **QEMU `virt` Regression Testing** | Minimal `qemu-virt.fragment` (`allnoconfig`) | `build/qemu-kernel/` | [build-qemu-kernel.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-qemu-kernel.sh) |
| **Stock Reference Preparation** | `kernel/stock.config` (untouched) | `build/kernel-6.6.118/` | [prepare-kernel.sh](file:///home/ross/projects/TB330FU-Linux/scripts/prepare-kernel.sh) |
| **TB330FU Target Kernel** | `kernel/stock.config` + `kernel/tb330fu-arch.fragment` | `build/tb330fu-kernel/` | [build-tb330fu-kernel.sh](file:///home/ross/projects/TB330FU-Linux/scripts/build-tb330fu-kernel.sh) |

Neither `kernel/stock.config` nor `build/qemu-kernel/` is ever modified or overwritten by the TB330FU device build.

---

## 2. Resource-Safe Compilation Constraints

- `kernel/stock.config` uses **`CONFIG_LTO_NONE=y`** (non-LTO linking), avoiding multi-gigabyte ThinLTO link memory spikes.
- Builds run strictly sequentially with **`-j2`** (matching 2 host CPU cores) while avoiding parallel QEMU/pacman runs.
- `./scripts/build-tb330fu-kernel.sh --prepare-only` validates Kconfig merging (`merge_config.sh -m` + `olddefconfig`), captures `build/tb330fu-kernel/config.delta`, confirms `kernelrelease == 6.6.118-android15-8-g0393b5aebcd1-4k`, and completes `modules_prepare` before committing CPU time to full `Image` compilation.

---

## 3. Automated Offline CRC Verification Pipeline

After `make -j2 Image` generates `build/tb330fu-kernel/vmlinux.symvers`, [scripts/verify-kernel-abi.py](file:///home/ross/projects/TB330FU-Linux/scripts/verify-kernel-abi.py) verifies:
1. Export CRC parity against `boot/Module.symvers` (`8,961` symbols) and `boot-debug/Module.symvers` (`16,163` symbols).
2. Every `__versions` import across all `344` stock vendor `.ko` modules (`vendor_ramdisk00` + `vendor_dlkm`, plus `system_dlkm` exports like `rfkill.ko` and `libarc4.ko`) matches our compiled kernel CRCs with **zero** missing or mismatched symbols.
3. No physical flashing or `boot.img` repacking occurs in Phase 3B.

---

## 4. Host Toolchain Patches & Verified Output

- `kernel/patches/libbpf-const-correctness.patch`: fixes host `libbpf` `const` qualifier compatibility.
- `kernel/patches/extract-cert-openssl-no-engine.patch`: guards `<openssl/engine.h>` and `ENGINE_*` calls with `#ifndef OPENSSL_NO_ENGINE` in `certs/extract-cert.c` for Arch Linux host `OpenSSL 4.1.1`.
- **Verified Outputs (`build/tb330fu-kernel/`):**
  - `arch/arm64/boot/Image` (`35M`, `Linux kernel ARM64 boot executable Image, little-endian, 4K pages`)
  - `vmlinux.symvers` (`985K`, `16,382` exports; `0` CRC mismatches vs `boot.img`, `0` broken/mismatched imports across `344` vendor `.ko`s)
