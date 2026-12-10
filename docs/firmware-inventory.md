# Firmware & Bootloader Inventory — Lenovo Tab M11 (TB330FU)

**Status:** `VERIFIED` on-device state via ADB on `2026-12-10`; stock recovery firmware package acquisition is `BLOCKED`.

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

## Firmware Acquisition Candidates (`TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`)

| Candidate / Source | URL / Channel | Exact Filename / Build | Size | Published Checksum | Official vs. Third-Party | Package Type & Partition Images | Status |
|---|---|---|---|---|---|---|---|
| **Lenovo Software Fix (LMSA)** | `https://pcsupport.lenovo.com/us/en/downloads/ds101291-rescue-and-smart-assistant-lmsa` | Matched by model + S/N | `UNKNOWN` | `UNKNOWN` | Official Lenovo service tool | Full factory rescue ROM (expected; `UNVERIFIED` until downloaded) | `BLOCKED` (Windows login failing) |
| **HalabTech** | `halabtech.com` (account-gated) | `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip` | `5.85 GB` | `UNKNOWN` (not published) | Third-party paid archive | Full factory size (~5.85 GB); exact `boot`/`vendor_boot`/`init_boot`/`vbmeta`/`dtbo` presence `UNKNOWN` | `BLOCKED` (membership limit; do not purchase) |
| **Lolinet Mirror** | `https://mirrors.lolinet.com/firmware/lenowow/2023/Tab_M11_2024/TB330FU/` | `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.138_ST_250614.zip` (and `17.0.074_ST_250417.zip`) | `6,323,661 KB` / `6,312,633 KB` | None listed in directory | Third-party mirror of official ROW zips | Full factory packages; **older builds (`17.0.138` / `17.0.074`)** | `UNSUPPORTED` for `17.0.502` recovery (version mismatch) |
| **Internet Archive** | `https://archive.org` (`advancedsearch.php?q=TB330FU`) | None (`numFound: 0`) | N/A | N/A | Community archive | Not hosted | `UNSUPPORTED` (not found) |
| **Upstream Linux Ports** | `nevedoma-zverushka`, `tb330fu-ubuntu` | `ROW074` (`6.6.30`) / `6.6.82` | N/A | N/A | Community repos | Neither redistributes stock firmware or documents `17.0.502_ST_261010` | `UNSUPPORTED` as firmware source |

## Critical Engineering Implications

1. **Newer GKI Kernel (`6.6.118-android15-8`):**
   - Your tablet runs a newer Android 15 kernel (`6.6.118`, Jan 2026) than both `nevedoma-zverushka` (`6.6.82`) and `tb330fu-ubuntu` (`6.6.30`).
   - Because GKI enforces strict `vermagic`, `CONFIG_MODVERSIONS` symbol CRCs, and split-BTF matching, prebuilt modules or `vendor_boot` images from older builds (`6.6.30` / `6.6.82` / `17.0.138`) **must not** be mixed with this kernel.
2. **Locked Bootloader & Green Verified Boot:**
   - `ro.boot.flash.locked = 1` and `sys.oem_unlock_allowed = 0` (OEM unlocking toggle is selectable in Developer options, left OFF).
   - Physical-device boot experiments remain `BLOCKED` until an exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` factory package is obtained and verified.
3. **Partition Layout:**
   - See [partition-map.md](file:///home/ross/projects/TB330FU-Linux/docs/partition-map.md) for the full `/dev/block/by-name/` mapping.
