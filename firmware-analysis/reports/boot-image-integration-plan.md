# TB330FU Boot Image & Stage 11 Initramfs Integration Plan (Stage 12E / 12G)

**Status:** `VERIFIED ON HOST` (offline `boot.img` v4 + `vendor_boot.img` v4 packaging & extraction) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Why `boot.img` Has a Zero-Byte Ramdisk

In Android 15 GKI Boot v4 (`S2003138_261010_ROW`), `boot.img` carries **only** the gzip-compressed `Image` (`ramdisk_size=0`), while `vendor_boot.img` carries all ramdisk fragments and the `MT6768` DTB. Putting the Stage 11 initramfs inside `boot.img` would deviate from Lenovo's `lk.img` split-boot layout; instead, the Stage 11 initramfs (`build/boot/stage1.cpio.lz4`) integrates into **`vendor_boot.img` fragment 2 (`init_boot`)**.

---

## 2. Offline Packaging Artifacts (`VERIFIED ON HOST`)

| Artifact | Source Script | Size | SHA-256 | Notes |
|---|---|---:|---|---|
| `build/tb330fu-boot/boot.img` | `scripts/pack-tb330fu-boot.sh` | `14,819,328` B (`<= 32 MiB`) | `416c59b0...` | `ANDROID!` v4, `ramdisk=0`, `Image.gz` (`6.6.118-android15-8-g0393b5aebcd1-4k`) |
| `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` | `scripts/repack-vendor-boot-v4.py` | `26,738,688` B (`<= 64 MiB`) | `c9fb1b7c...` | `VNDRBOOT` v4; `frag[0]` + `frag[1]` + `DTB` preserved byte-for-byte; `frag[2]` = `stage1.cpio.lz4` (`1,755,614` B) |

---

## 3. Early-Boot Module & Cmdline Notes

- **Early MediaTek modules:** `vendor_ramdisk00` provides `/lib/modules/*.ko` (`mtk-mmc.ko`, `clk-mt6768.ko`, `pinctrl-mtk-v2.ko`, `pinctrl-mt6768.ko`, `mtk-pmic-wrap.ko`, `mtk-scpsys-mt6768.ko`, `cqhci.ko`, `rpmb-mtk.ko`) and `modules.load`, which `boot/stage1.sh` loads automatically before storage discovery.
- **Root selection:** Stock DTB `chosen/bootargs` sets `root=/dev/ram` (for Android `init`). `stage1.sh` defaults to `11230000.mmc` partition `52` (`userdata`, `mmcblk0p52`) with fallback to `11240000.mmc` partition `1` (`mmcblk1p1`), or explicit `root=UUID=...` / `root=PARTUUID=...` / `root=LABEL=...` via `bootconfig` / `cmdline` when configured.
- **Physical compatibility caveat:** Offline `unpack_bootimg` and SHA-256 parity do **not** prove `lk.img` will boot these images on hardware without bootloader unlock and physical testing (`NOT TESTED ON PHYSICAL DEVICE`).
