# TB330FU-Linux Custom Initramfs Design (Stage 11B)

**Status:** `VERIFIED IN QEMU` (`scripts/pack-stage1-ramdisk.sh`, `tests/test-initramfs.sh`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Contents & Build Reproducibility

Built by [pack-stage1-ramdisk.sh](file:///home/ross/projects/TB330FU-Linux/scripts/pack-stage1-ramdisk.sh) into `build/boot/stage1.cpio` (`2.8M`) and `build/boot/stage1.cpio.lz4` (`1.7M`) with deterministic sorting (`LC_ALL=C sort -z`) and `--reproducible --owner=0:0`:
- `/init` (compiled C wrapper `boot/init.c` invoking `/etc/stage1.sh`)
- `/bin/busybox` (static ARM64 BusyBox containing `blkid`, `findfs`, `cttyhack`, `setsid`, `switch_root`, `poweroff`, `reboot`)
- `/etc/stage1.sh` (`boot/stage1.sh`)
- `/proc`, `/sys`, `/dev`, `/newroot`, `/lib/modules`

## 2. Root Filesystem Discovery

`boot/stage1.sh` resolves `root=` from `/proc/cmdline` in priority order:
1. `root=UUID=<uuid>`, `root=PARTUUID=<partuuid>`, `root=LABEL=<label>` via `/sys/class/block/*` node creation + `busybox blkid` matching.
2. `root=/dev/<name>` via `/sys/class/block/<name>/dev` polling (`MMC_DISCOVERY_TIMEOUT=10s`).
3. Auto-discovery fallback: internal eMMC controller `11230000.mmc` partition `52` (`userdata`), then microSD controller `11240000.mmc` partition `1`.

## 3. Early Hardware Modules vs. Built-in Drivers

On `TB330FU`, stock `kernel/stock.config` builds `ext4` and core `mmc` core layers in, while MediaTek-specific `mtk-mmc.ko`, `clk-mt6768.ko`, `pinctrl-mt6768.ko`, and `mtk-pmic-wrap.ko` reside in `vendor_ramdisk00/lib/modules/` (`modules.load`). `stage1.sh` loads `/lib/modules/modules.load` if present before storage discovery.
