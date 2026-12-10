# `panfrost` Out-of-Tree Module Provenance

- **Upstream Sources:**
  - `drivers/gpu/drm/panfrost/` & `drivers/gpu/drm/scheduler/` from AOSP `kernel/common` (`6.6.118`, `GPL-2.0`)
  - `patch_panfrost.py`, `tb330fu_gpu.c`, `tb330fu_gpu.h`, `tb330fu_drm_compat.c`, `noexport.h` from [`Barley-Project/tb330fu-ubuntu`](https://github.com/Barley-Project/tb330fu-ubuntu) (`GPL-2.0` / `GPL-3.0-or-later`)
- **Note:** Compiling `panfrost.ko` against `build/kernel-6.6.118/` validates source and Kbuild/Clang `r510928` compatibility only. Symbol CRCs (`Module.symvers`) and split-BTF against the stock `17.0.502` `boot.img` remain `UNVERIFIED` until stock `boot.img` is extracted.
