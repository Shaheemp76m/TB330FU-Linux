# TB330FU Stock Firmware Restoration Evidence Summary (Stage 13 §10)

**Status:** `VERIFIED FROM FIRMWARE` (read-only audit of `firmware/` and `firmware-analysis/working-copies/`)

---

## 1. Confirmed Package Identity

- **Exact Build Fingerprint (`avbtool info_image`):** `Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys`
- **Release Tag:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`
- **Anti-Rollback Index:** `0` (`boot.img`, `vendor_boot.img`, `dtbo.img`, `vbmeta.img`)

## 2. Embedded `init_boot` and `recovery` Confirmation

- `firmware/image/` omits standalone `init_boot.img` and `recovery.img` because Android 15 `TB330FU` embeds both inside `vendor_boot.img` v4:
  - `vendor_ramdisk00` (`""`, `type=1` `PLATFORM`, `7,081,946` B): MediaTek early `.ko`s + `fstab.mt6768`
  - `vendor_ramdisk01` (`"recovery"`, `type=2` `RECOVERY`, `17,732,269` B): stock recovery + `fastbootd`
  - `vendor_ramdisk02` (`"init_boot"`, `type=1` `PLATFORM`, `2,772,501` B): Android `/init` + `snapuserd` + `build.prop`
- Thus, the absence of standalone `init_boot.img` / `recovery.img` files does **not** make the factory package incomplete. Full per-file sizes and SHA-256 digests are recorded in [stock-firmware-completeness.md](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/reports/stock-firmware-completeness.md) and [checksums.sha256](file:///home/ross/projects/TB330FU-Linux/firmware-analysis/inventory/checksums.sha256).
