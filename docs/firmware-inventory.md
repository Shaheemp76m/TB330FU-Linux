# Firmware & Bootloader Inventory — Lenovo Tab M11 (TB330FU)

**Status:** `VERIFIED` via ADB on 2026-12-10.

## On-Device Firmware State

| Property | Value | Status |
|---|---|---|
| Build Display ID | `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` | `VERIFIED` |
| Android Version | `15` (`ro.build.version.release`) | `VERIFIED` |
| Security Patch | `2026-10-05` (`ro.build.version.security_patch`) | `VERIFIED` |
| Build Fingerprint | `Lenovo/TB330FU/TB330FU:15/AP3A.240905.015.A2/S2003138_261010_ROW:user/release-keys` | `VERIFIED` |
| Kernel Release | `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k #1 SMP PREEMPT Sat Jan 3 21:50:53 UTC 2026 aarch64` | `VERIFIED` |
| Active Slot | `_a` (`ro.boot.slot_suffix`) | `VERIFIED` |
| Verified Boot State | `green` (`ro.boot.verifiedbootstate`) | `VERIFIED` |
| Bootloader Flash Lock | `1` — **LOCKED** (`ro.boot.flash.locked`) | `VERIFIED` |
| VBMeta Device State | `locked` (`ro.boot.vbmeta.device_state`) | `VERIFIED` |
| OEM Unlock Allowed | `0` — **DISABLED** (`sys.oem_unlock_allowed`) | `VERIFIED` |

## Critical Engineering Implications

1. **Newer GKI Kernel (`6.6.118-android15-8`):**
   - Your tablet runs a newer Android 15 kernel (`6.6.118`, Jan 2026) than both `nevedoma-zverushka` (`6.6.82`) and `tb330fu-ubuntu` (`6.6.30`).
   - Because GKI enforces strict `vermagic`, `CONFIG_MODVERSIONS` symbol CRCs, and split-BTF matching, prebuilt modules or `vendor_boot` images from older builds (`6.6.30` / `6.6.82`) **must not** be mixed with this kernel.
2. **Locked Bootloader & Green Verified Boot:**
   - `ro.boot.flash.locked = 1` and `sys.oem_unlock_allowed = 0`.
   - No flashing is possible or permitted right now. Before any future unlock is considered, we must first locate/verify the exact stock firmware package for `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (or `S2003138_261010_ROW`) so a complete restoration path exists.
3. **Partition Layout:**
   - See [partition-map.md](file:///home/ross/projects/TB330FU-Linux/docs/partition-map.md) for the full `/dev/block/by-name/` mapping.
