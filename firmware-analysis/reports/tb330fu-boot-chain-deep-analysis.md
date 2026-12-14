# TB330FU Android 15 Boot-Chain Deep Analysis (Stage 12C)

**Status:** `VERIFIED FROM FIRMWARE` (`boot.img`, `vendor_boot.img`, `dtbo.img`, `vbmeta.img`, `lk.img`, `preloader`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Observed Boot Sequence

1. **MediaTek BootROM -> Preloader (`preloader_barley_row_wifi.bin` on `mmcblk0boot0/1`):**
   - Initializes LPDDR4X RAM, PMIC (`mt6358`), and eMMC (`11230000.mmc`), then loads `tee`, `gz`, `scp`, `spmfw`, `sspm`, and `lk` (`mmcblk0p27`/`p45`).
2. **Little Kernel (`lk.img`):**
   - Reads A/B slot metadata (`_a` active on inspected unit) and `misc` BCB (Bootloader Control Block).
   - Evaluates AVB 2.0 via `vbmeta` (`p8`/`p11`, `SHA256_RSA4096`, chained to `boot`, `vbmeta_system`, `vbmeta_vendor`, `vendor_boot`, `dtbo`).
   - On a **locked** device (`verifiedbootstate=green`), any modified `boot` or `vendor_boot` fails AVB verification. On an **unlocked** device, AVB allows custom `boot`/`vendor_boot` (`orange` state).
3. **Boot v4 + Vendor Boot v4 Loading (`boot` `p28` + `vendor_boot` `p29`):**
   - `boot.img` (`header_version=4`, `ramdisk_size=0`) supplies the gzip-compressed ARM64 kernel `Image` (`0x40080000`).
   - `vendor_boot.img` (`header_version=4`) supplies the `MT6768` FDT (`0x4bc80000`), `dtbo.img` overlays, `bootopt=64S3,32N2,64N2`, and the concatenated vendor ramdisk fragments (`0x47c80000`).
4. **Ramdisk Selection by `lk`:**
   - **Normal boot:** `lk` concatenates `type=1` (`PLATFORM`) fragments (`vendor_ramdisk00` + `vendor_ramdisk02`).
   - **Recovery boot:** `lk` concatenates `vendor_ramdisk00` (`PLATFORM`) + `vendor_ramdisk01` (`RECOVERY`).
5. **Kernel Handoff -> `/init`:**
   - Linux unpacks the concatenated LZ4 CPIOs into rootfs, executes `/init`, which runs our Stage 11 `/etc/stage1.sh` (when `vendor_ramdisk02` is replaced) -> `switch_root` -> Arch Linux ARM `systemd` PID 1.
