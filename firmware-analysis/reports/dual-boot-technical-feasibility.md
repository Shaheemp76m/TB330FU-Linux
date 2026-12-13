# TB330FU Dual-Boot & External Rootfs Technical Feasibility Report (Stage 8B — Priority 9)

**Status:** `VERIFIED FROM FIRMWARE` (based on `lk.img`, `vendor_boot.img` v4, `vbmeta.img`, `fstab.mt6768`, `vendor_boot/dtb.dts`, and `docs/partition-map.md`)  
**Safety Boundary:** Physical tablet bootloader is `LOCKED` (`ro.boot.flash.locked=1`, `sys.oem_unlock_allowed=0`). No flashing, unlocking, or partition edits are authorized or implemented.

---

## 1. How the Stock Bootloader (`lk.img` + `AVB`) Selects and Loads an OS

Verified via `strings firmware/image/lk.img` and `avbtool info_image`:

1. **Preloader -> `lk.img` (`mmcblk0p27`/`p45`):** Little Kernel initializes internal eMMC (`NAND/EMMC init`) and selects the active slot (`_a` or `_b` via `misc` / BCB / bootctrl).
2. **AVB 2.0 Verification (`vbmeta.img` `p8`):** When bootloader is locked (`green` state), `lk` verifies `SHA256_RSA4096` on `vbmeta` and chained partitions (`boot`, `vendor_boot`, `dtbo`, `vbmeta_system`, `vbmeta_vendor`). Modified kernels/ramdisks **cannot** boot while locked.
3. **Boot Modes Supported by `lk`:**
   - **Normal Boot:** Loads `boot` (`p28`) + `vendor_boot` `type=0x1` fragments (`vendor_ramdisk00` + `vendor_ramdisk02` `init_boot`).
   - **Recovery Mode (`mediatek,kpd-hw-recovery-key` / `misc`):** Loads `boot` + `vendor_ramdisk00` + `vendor_ramdisk01` (`type=0x2` `recovery`).
   - **Fastboot / Power-off Charging Mode.**
4. **Can `lk` load a kernel from microSD or USB?**
   - **NO (`UNSUPPORTED` in stock `lk`):** `lk.img` reads boot images (`mboot_android_load_bootimg_hdr`) strictly from internal eMMC GPT partitions (`boot`, `vendor_boot`, `recovery`). Neither microSD (`11240000.mmc`) nor USB mass storage is supported as a `lk` kernel source.

---

## 2. Why Internal `userdata` Dual-Boot Is Destructive Without Repartitioning

Verified from `vendor_ramdisk00/first_stage_ramdisk/fstab.mt6768` (line 44):
- `/dev/block/by-name/userdata` (`mmcblk0p52`) uses `f2fs` with `fileencryption=aes-256-xts:aes-256-cts:v2,keydirectory=/metadata/vold/metadata_encryption` (`inlinecrypt`).
- Upstream Ubuntu ports (`nevedoma-zverushka`, `tb330fu-ubuntu`) reformat `userdata` to `ext4`, **wiping Android user data**.
- Shrinking an encrypted `f2fs` `userdata` partition safely to split internal storage is high-risk unless backed up cleanly.

---

## 3. Feasible Dual-Boot Architectures (Ordered by Android Preservation Safety)

### Option A (`RECOMMENDED` for Android-Preserving Dual-Boot): Slot-B or Recovery Kernel + microSD (`11240000.mmc`) Rootfs

- **Evidence:**
  - `vendor_boot/dtb.dts` has `mmc@11240000` (`mediatek,mt6768-mmc`) set to `status = "okay"`.
  - `fstab.mt6768` confirms `/devices/platform/11240000.mmc*` (`sdcard1`).
  - `boot/stage1.sh` already implements controller-based fallback (`11230000.mmc` eMMC -> `11240000.mmc` SD card partition 1).
- **How it works (requires unlocked bootloader once authorized):**
  - Keep **Slot `_a`** (`boot_a`, `vendor_boot_a`, `super`, `userdata`) **100% untouched stock Android 15**.
  - Flash Linux kernel (`boot_b`) + custom `stage1` (`vendor_boot_b`, with `vendor_ramdisk00` modules + our `stage1.cpio` replacing `init_boot`) to **Slot `_b`**, OR keep a single `stage1` capable of **chainloading** Android's `init_boot` when no Linux microSD is inserted!
  - Store the entire **Arch Linux ARM (`aarch64`) root filesystem** on a fast **UHS microSD card (`/dev/mmcblk1p1`, ext4)** — leaving Android's encrypted `userdata` completely intact!
- **Verified Caveat (`tb330fu-ubuntu/docs/08-flash-and-recovery.md`):**
  - Observed on real hardware: **failed boots do NOT automatically fall back between slots `_a` and `_b`** (`current-slot` remains unchanged; switching requires `fastboot set_active a/b` or `bootctrl`). Furthermore, check whether `vbmeta_b` / `dtbo_b` / `super` slot selection interact before testing Slot `_b` (`REQUIRES PHYSICAL TEST`).
- **Even Safer Variant (Key/Presence-Selected `stage1` in Slot `_a` or `boot_b`):**
  - If `boot_b` + `vendor_boot_b` work independently via `fastboot --set-active=b` / `a` (or Android `bootctl` + Linux `tb330fu-boot-android` tool updating `misc`/BCB/slot!), the user can switch OS cleanly with **zero risk to Android `userdata`**.

### Option B: Internal `userdata` Replace (Single-OS Linux)
- Reformat `mmcblk0p52` (`userdata`) to `ext4` (destroys Android data, fastest I/O).

### Option C: USB External Rootfs (`11200000.usb0`)
- **Feasible in `stage1`, with caveats:** `musb_hdrc.ko` + `phy-mtk-tphy.ko` + `aw35615_whole.ko` + USB storage modules (`usb-storage.ko` / `uas.ko` — **currently built-in/missing check required in `stock.config`!**) can mount a USB drive after `stage1` loads USB host & Type-C role-switch modules, **limited to USB 2.0 speeds (~35–40 MB/s max)**. Suitable for emergency/cyberdeck external drives, not primary fast rootfs compared to UHS microSD or eMMC.

---

## 4. Remaining Unknowns (Cannot Be Verified Without Physical Device)

1. Whether `TB330FU` `lk.img` reliably boots Linux from **Slot `_b`** while `super` (`system_b`/`vendor_b`) stays unmodified or unused (note: `system_other.img` exists in `firmware/image/`!).
2. Whether `11240000.mmc` microSD UHS-I speed and card-detect work reliably at `stage1` coldboot without extra regulator/DT tweaks.
3. Official `OEM Unlocking` + `fastboot flashing unlock` behavior on this exact Lenovo `ZUI 17.0.502_ST_261010` build.
