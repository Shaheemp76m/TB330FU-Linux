# Recovery Plan — Lenovo Tab M11 (TB330FU)

**Status:** `DRAFT` (`NOT TESTED` on target hardware)

## Mandatory Safety Rules

1. **No flashing or bootloader unlocking** until Phase 0 ADB reconnaissance is complete and stock partition backups are verified.
2. **Never mix firmware variants:** Do not flash `TB330XU` images or mismatched `boot` (`g94` vs `gda`) and `vendor_boot` images.
3. **Preserve stock recovery path:** Before any modification, back up the active and inactive slots of `boot`, `vendor_boot`, `dtbo`, and `vbmeta`, plus `nvdata`/`nvram` and `userdata` (if user data is needed).

## Pre-Modification Backup Checklist (To Be Verified in Phase 0/4)

- [ ] Confirm exact model (`TB330FU`) and active slot (`_a` or `_b`).
- [ ] Check `ro.boot.flash.locked` and `ro.boot.verifiedbootstate`.
- [ ] Obtain matching stock Lenovo firmware package for the exact installed `ro.build.display.id`.
- [ ] Back up `boot_a/b`, `vendor_boot_a/b`, `dtbo_a/b`, `vbmeta_a/b` with SHA-256 checksums stored off-device.

## Recovery Tiers (Per Upstream `tb330fu-ubuntu` & `nevedoma-zverushka` Findings)

| Failure Scenario | Recovery Mechanism | Status on Our Unit |
|---|---|---|
| **Userspace / Desktop fails to start** | USB NCM (`usb0`) SSH access; fallback to TTY or SD card root (`mmcblk1p1`) | `NOT TESTED` |
| **Bad `vendor_boot` or `boot` image (bootloop)** | Boot into `fastboot` via hardware key combo and flash known-good stock `vendor_boot_<slot>` / `boot_<slot>` | `NOT TESTED` |
| **Kernel panic during boot** | Inspect `expdb` (`p6`, LK `kedump` log) on next boot or via BROM | `NOT TESTED` |
| **Fastboot unreachable (hard brick / bad LK)** | MediaTek BROM mode + `mtkclient` (note: `tb330fu-ubuntu` references `mtkclient-tb330fu-carbonara`) | `NOT TESTED` |

> [!WARNING]
> Exact hardware key combinations for `fastboot` and MediaTek BROM mode on this specific TB330FU unit have not yet been tested (`NOT TESTED`).
