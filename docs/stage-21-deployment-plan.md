# Stage 21 — First Native TB330FU-Linux Deployment Plan

**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, MT8786 / MT6768)  
**Bootloader State:** Unlocked (`ro.boot.flash.locked=0`, `ro.boot.verifiedbootstate=orange`, `ro.boot.vbmeta.device_state=unlocked`)  
**Active Slot:** `_a` (`ro.boot.slot_suffix=_a`)  
**Scope:** Pre-deployment audit, partition mapping, exact deployment sequence, first-boot diagnostics, and rollback plan. **No flashing or erasing executed.**

---

## 1. Release Artifact Audit

| Artifact | Path | Size | SHA-256 |
|---|---|---|---|
| Kernel + v4 boot image | `build/tb330fu-boot/boot.img` | 15 MiB | `416c59b0d32f0a2d546fd2c1ddfd84bfe053e1f4677735d5edc3ec75b014ceb4` |
| Vendor boot v4 (DTB + `stage1.cpio.lz4`) | `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` | 27.2 MiB (`28,549,120` B) | `baaaa14371166d9a5709f9c3b85b319d62cf7422c0e893d5d1ddd44ab3ab6829` |
| Stage-1 initramfs (with `e2fsck` + `resize2fs`) | `build/boot/stage1.cpio.lz4` | 3.4 MiB (`3,564,626` B) | `1856a723f7052058f648b327d51defeefed4ca604c7030c971a5bf5d6da5b1ab` |
| Arch Linux ARM rootfs (raw ext4) | `build/archarm-rootfs.ext4` | 2.5 GiB | `df38c0e8fdcf73dd13d0bd9646ae6f733ec778892818026c48166dfd96d8ee26` |
| Arch Linux ARM rootfs (Android sparse) | `build/archarm-rootfs.simg` | 703 MiB | `b07cf01bc1ab9db139be68aeaadf2c3a5069e714522e2079c6ec89e8c1b5e7dc` |

---

## 2. Physical Partition Mapping (`_a` Active Slot)

From Stage 19 `mtkclient printgpt` (`Total disk size: 0x0000000e67800000`):

| Partition | GPT Length | Artifact Size | Fit / Notes |
|---|---|---|---|
| `boot_a` | `0x02000000` (**32 MiB**) | 15 MiB | **FITS** (17 MiB headroom); Android boot v4 |
| `vendor_boot_a` | `0x04000000` (**64 MiB**) | 27.2 MiB | **FITS** (36.8 MiB headroom); vendor_boot v4 (`stage1.cpio.lz4` with `e2fsck`/`resize2fs` + patched DTB) |
| `vbmeta_a` | `0x00800000` (**8 MiB**) | 8 MiB | Flash stock `vbmeta_a.bin` with `--disable-verity --disable-verification` |
| `userdata` | `0x0b54cf8000` (**45.32 GiB**) | 703 MiB sparse (2.5 GiB raw) | **FITS**; `archarm-rootfs.simg` (`98` chunks, max `64.00 MiB <= 128 MiB` `max-download-size`); overwrites stock F2FS superblock with ext4 (`UUID=7b330f01-...`) and auto-expands via `resize2fs` pre-mount on first boot |

- **Slot `_b` untouched:** `boot_b`, `vendor_boot_b`, `vbmeta_b`, and `lk_b` remain 100% stock as an untouched fallback slot.

---

## 3. Exact Deployment Sequence (For Review — NOT Executed)

> **Warning:** Flashing `userdata` with `archarm-rootfs.ext4` **replaces Android's `userdata`**. Ensure all personal Android data is backed up first.

1. **Enter primary bootloader Fastboot (`is-userspace: no`, NOT `fastbootd`):**
   ```bash
   adb reboot bootloader
   fastboot getvar unlocked        # must be: yes
   fastboot getvar is-userspace    # must be: no
   fastboot getvar current-slot    # expected: a
   ```
2. **Disable AVB verification on `vbmeta_a`:**
   ```bash
   fastboot flash --disable-verity --disable-verification vbmeta_a build/mtkclient-backups/vbmeta_a.bin
   ```
3. **Flash `boot_a` and `vendor_boot_a`:**
   ```bash
   fastboot flash boot_a build/tb330fu-boot/boot.img
   fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img
   ```
4. **Flash native Arch Linux ARM rootfs (`archarm-rootfs.simg`) to `userdata`:**
   ```bash
   fastboot flash userdata build/archarm-rootfs.simg
   ```
   *(Fallback if `lk` rejects ext4 on `partition-type:userdata: f2fs`: flash `build/archarm-rootfs.ext4` via `mtkclient w userdata build/archarm-rootfs.ext4` in BROM.)*
5. **Reboot into TB330FU-Linux:**
   ```bash
   fastboot reboot
   ```

---

## 4. First-Boot Diagnostics & Verification

1. **USB-C NCM Networking & SSH:**
   - Connect USB-C cable to Arch Linux host; check `ip link` / `dmesg` for `usb0` / `enp*` NCM interface (`10.42.0.1` / `192.168.7.2` per `systemd-networkd` config).
   - SSH into `tb330fu@<tablet-ip>`.
2. **Systemd & Hardware Diagnostics:**
   - Verify `systemctl status` (`PID 1` = `systemd`, no failed critical units).
   - Run `sudo tb330fu-hwtest` to audit all 17 subsystems (CPU, RAM, eMMC, USB OTG, display, Mali-G52 GPU, `NVT36523N` touch, Wi-Fi, Bluetooth, audio, battery, thermal).
3. **If `stage1.sh` fails to mount root:**
   - It drops to the Stage 11 emergency shell with boot-stage logs (`/run/tb330fu-boot.log`).

---

## 5. Rollback & Recovery Procedure

Because `boot_b`, `vendor_boot_b`, `vbmeta_b` remain stock and all 13 partitions are backed up in `build/mtkclient-backups/` (`13/13` SHA-256 verified):
- **Fastboot rollback (if `lk_a` / Fastboot is reachable):**
  ```bash
  fastboot flash vbmeta_a build/mtkclient-backups/vbmeta_a.bin
  fastboot flash boot_a build/mtkclient-backups/boot_a.bin
  fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
  fastboot erase userdata   # Android will re-initialize userdata on boot
  fastboot reboot
  ```
- **BROM rollback (if Fastboot is unreachable):**
  Use `mtkclient` in BROM (`0e8d:0003`) to restore `boot_a.bin`, `vendor_boot_a.bin`, `vbmeta_a.bin`, and `lk_a.bin` from `build/mtkclient-backups/`.
