# Fastboot Recovery Feasibility & Limitations (Stage 13 — Route B)

**Status:** `VERIFIED ON HOST` (`fastboot 37.0.0p1-android-tools`) / `VERIFIED FROM FIRMWARE` / `COMMUNITY-REPORTED` (`NOT TESTED ON PHYSICAL DEVICE`)

---

## 1. Host Tooling & Observed Device State

- **Host Executable (`VERIFIED ON HOST`):** `/usr/bin/fastboot` (`fastboot version 37.0.0p1-android-tools`).
- **Observed Tablet State (`VERIFIED` via ADB):** `ro.boot.flash.locked = 1`, `ro.boot.verifiedbootstate = green`, `ro.boot.vbmeta.device_state = locked`, active slot `_a`, `sys.oem_unlock_allowed = 0` (OEM Unlocking toggle is selectable in Developer Options, kept OFF).

## 2. Read-Only Protocol vs. Flash Authorization (Correction to Stage 12)

| Operation | Locked Bootloader (`locked=1`) | Unlocked Bootloader (`locked=0`) | Notes |
|---|---|---|---|
| `fastboot devices`, `fastboot getvar all`, `fastboot getvar is-userspace` | **Available (read-only)** (`VERIFIED` protocol) | **Available (read-only)** | Safe read-only queries; distinguishes `lk` bootloader vs `fastbootd` (`is-userspace: yes`) |
| `fastboot flash <partition>` / `fastboot erase` | **REJECTED** | **Allowed** (for flashable partitions; `lk` intact required) | Fastboot availability does **not** imply flash authorization |
| `fastboot flashing unlock` | **FAILS / UNSUPPORTED** (`COMMUNITY-REPORTED`) | N/A | `Grohle/de-roo-m11` & XDA report `fastboot flashing unlock` does not exist on `TB330FU` A15 `lk` (`Sn Image Auth fail` without Lenovo `sn.img`) |

## 3. Anti-Rollback & `lk` Dependency

- **AVB Rollback Index (`VERIFIED FROM FIRMWARE`):** `avbtool info_image` shows `rollback_index: 0` on `boot.img`, `vendor_boot.img`, `dtbo.img`, and `vbmeta.img`.
- **If `lk` Is Damaged:** Fastboot is **completely inaccessible** (`lk.img` provides `fastboot`). Recovery must fall back to MediaTek BROM/Preloader (Route C / Route A).
- **Summary:** Fastboot is **NOT** a standalone recovery path on a locked `TB330FU`, and official `fastboot flashing unlock` eligibility on our exact unit is **`UNKNOWN` / `NOT TESTED`**.
