# Stage 57: TB330FU RAM Research & Optimization

## Overview
Deep audit of physical and live memory usage on the Lenovo Tab M11 (`tb330fu`, MediaTek MT8786, 4 GiB LPDDR4X, Arch Linux ARM + Hyprland), followed by Tier 1 (kernel VM, zram, OOM) and Tier 2 (userspace/service memory limits) optimizations.

---

## 1. Hardware & Device-Tree Memory Layout

- **Physical RAM:** 4 GiB LPDDR4X
- **Usable `MemTotal`:** `3,905,348 kB` (`~3.72 GiB`)
- **Device Tree `reserved-memory` (`/sys/firmware/devicetree/base/reserved-memory/`):** `624.86 MiB` total
  - **Reusable CMA (`ssmr-reserved-cma_memory`):** `464.00 MiB` (part of `CmaTotal: 491,520 kB` = `480 MiB`). Available for movable user/pagecache pages unless claimed by MediaTek SSMR/TEE/camera drivers.
  - **Non-reusable (`no-map` / firmware-reserved):** `~160.86 MiB`:
    - `mblock-11-tee-reserved`: `60.00 MiB`
    - `mblock-17-framebuffer`: `31.12 MiB` (LK bootloader framebuffer used by `tb330fu_con`)
    - `mblock-3-gz` (GenieZone hypervisor): `20.00 MiB`
    - `reserve-memory-scp_share` + `mblock-19-SCP-reserved`: `19.00 MiB`
    - `mblock-13-tee_ree_reserved` + `mblock-9-tee-secmem`: `14.00 MiB`
    - `reserve-memory-sspm_share` + `mblock-10-SSPM-reserved`: `5.81 MiB`
    - `wifi-reserve-memory` + `consys-reserve-memory`: `8.06 MiB`
    - ATF/pstore/ramoops/log buffers: `~2.87 MiB`

### Baseline Live Memory & Services (Before Optimization)
- `MemFree`: `~1.28 GiB`, `MemAvailable`: `~2.77 GiB`, `AnonPages`: `~647 MiB`, `Shmem`: `~124 MiB`, `Unevictable`: `~106 MiB`, `Slab`: `~130 MiB`
- `zram0`: `2.0 GiB` with `lz4` (`0 B` used)
- `MGLRU`: enabled (`0x0003`); `PSI` (`/proc/pressure/memory`): enabled; `THP`: `never`; `systemd-oomd`: disabled
- `tailscaled.service`: `96.1 MiB` cgroup
- `tb330fu-hyprland.service`: `518.1 MiB` cgroup (`Hyprland` ~173 MiB, `kitty` + `kitten` ~167 MiB, `Xwayland` ~62 MiB, `waybar` ~53 MiB, portals ~84 MiB)
- `/tmp` and `/dev/shm` tmpfs: uncapped `1.9 GiB` (50% of RAM)

---

## 2. Implemented Optimizations

### Tier 1: Kernel VM, ZRAM & OOM Protection
1. **4 GiB `zstd` ZRAM** ([tb330fu-zram](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/usr/libexec/tb330fu-zram)):
   - Switched compression algorithm from `lz4` to `zstd` (with `lz4` fallback) for higher compression ratio (~2.8–3.2:1 vs ~2:1).
   - Increased `/dev/zram0` `disksize` from `2 GiB` (`2147483648`) to `4 GiB` (`4294967296`).
2. **VM `sysctl` Tuning** ([99-tb330fu-vm.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/sysctl.d/99-tb330fu-vm.conf)):
   - `vm.swappiness = 150`: prefer compressing idle anonymous pages into zram over evicting hot file cache.
   - `vm.page-cluster = 0`: disable 8-page swap readahead for RAM-backed random-access zram.
   - `vm.watermark_boost_factor = 0` & `vm.watermark_scale_factor = 125`: wake `kswapd` earlier to prevent direct-reclaim UI stutters.
   - `vm.vfs_cache_pressure = 50`: retain dentry/inode caches longer.
   - `vm.dirty_background_bytes = 16777216` & `vm.dirty_bytes = 67108864`: cap dirty eMMC writeback buffers at 16 MiB / 64 MiB.
3. **Userspace OOM Protection:**
   - Enabled and started `systemd-oomd.service` + `systemd-oomd.socket` (backed by active kernel PSI).

### Tier 2: Systemd & Userspace Memory Caps
1. **`tailscaled` Go Heap Cap** ([tailscaled.service.d/memory.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tailscaled.service.d/memory.conf)):
   - Set `GOMEMLIMIT=40MiB` and `GOGC=25`.
2. **`/tmp` Tmpfs Cap** ([tmp.mount.d/size.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/system/tmp.mount.d/size.conf)):
   - Capped `/tmp` at `512M` (`Options=mode=1777,strictatime,nosuid,nodev,size=512M`) instead of `1.9 GiB`.
3. **`journald` Runtime Buffer Cap** ([journald.conf.d/tb330fu.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/systemd/journald.conf.d/tb330fu.conf)):
   - Added `RuntimeMaxUse=16M` alongside `Storage=persistent` and `SystemMaxUse=128M`.
4. **Disable Accessibility Bus Bridge** ([90-tb330fu-ram.conf](file:///home/max/projects/TB330FU-Linux/rootfs/overlay/etc/environment.d/90-tb330fu-ram.conf)):
   - Set `NO_AT_BRIDGE=1` to avoid spawning `at-spi-dbus-bus` overhead per GTK/Electron app.

---

## 3. Verification on Physical Tablet

- `/dev/zram0`: `zstd`, `4G` disksize, `8` streams (`[SWAP]`)
- `sysctl`: `vm.swappiness = 150`, `vm.page-cluster = 0`, `vm.watermark_scale_factor = 125`
- `systemd-oomd.service`: `enabled` and `active`
- `/tmp`: `512M` (`2.7M` used, `510M` available)
- `tailscaled.service` cgroup memory: reduced from **`96.1M`** to **`21.6M`**

---

## 4. Optional Future / Extreme Optimizations (Not Applied)

- **Hyprland user config (`~/.config/hypr/`):** switch terminal from `kitty` (~167 MiB) to `/usr/bin/foot` (~10–20 MiB); set `xwayland { enabled = false }` (~62 MiB saved) if X11 apps are not needed.
- **Networking consolidation:** replace `NetworkManager` + `wpa_supplicant` (~38 MiB) with `iwd` + `systemd-networkd`.
- **ZRAM writeback (`CONFIG_ZRAM_WRITEBACK`):** remove `-UCONFIG_ZRAM_WRITEBACK` in [build-zram.sh](file:///home/max/projects/TB330FU-Linux/scripts/build-zram.sh) to allow evicting incompressible/idle zram pages to an eMMC backing file.
- **Kernel cmdline:** reduce duplicate `log_buf_len=2m` to `256K` (`~1.75 MiB` saved) and quiet `wlan_drv_gen4m_6768` link-quality log spam.
