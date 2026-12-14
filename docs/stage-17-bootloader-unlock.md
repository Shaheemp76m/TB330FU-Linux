# Stage 17 — Bootloader Unlock Script & Eligibility Analysis

**Script:** [unlock-bootloader.sh](file:///home/ross/projects/TB330FU-Linux/scripts/unlock-bootloader.sh)  
**Target:** Lenovo Tab M11 TB330FU Wi-Fi (`barley_row_wifi`)  
**Status:** `VERIFIED ON HOST` (mocked validation tests) / Physical unlock **NOT EXECUTED**

---

## 1. Investigation of `unlock_ability = 16777216`

- With **OEM unlocking OFF** (`sys.oem_unlock_allowed = 0`), `lk` returned `unlock_ability = 0`.
- With **OEM unlocking ON** (`sys.oem_unlock_allowed = 1`), `lk` returned `unlock_ability = 16777216` (`0x01000000`).
- **Interpretation:** `0x01000000` is `1 << 24` (the boolean `1` in the most-significant byte of a 32-bit integer due to endianness/bit-shift in MediaTek `lk`'s `get_unlock_ability` handler).
- **Important Caveat:** A non-zero `unlock_ability` reflects the Android OEM-unlock toggle state, **not** guaranteed Lenovo server/token authorization. Community reports (`Grohle/de-roo-m11`) note `fastboot flashing unlock` may still fail on `TB330FU` Android 15 without a Lenovo `sn.img`.

---

## 2. Script Safety Gates (`scripts/unlock-bootloader.sh`)

1. Verifies `adb` and `fastboot` exist.
2. Enforces **exactly 1** connected device (rejects `0` or `>1` devices).
3. Verifies `barley_row_wifi` + `TB330FU` (ADB) or `version-bootloader: barley_row_wifi-*` (Fastboot).
4. Verifies `locked=1` / `unlocked=no` and `sys.oem_unlock_allowed=1` / non-zero `unlock_ability`.
5. Displays `fastboot flashing unlock`, warns about **factory reset / `userdata` erasure**, and logs redacted preflight output to `build/logs/unlock-preflight-*.log`.
6. Never runs `fastboot flashing unlock` in `--preflight-only` / `--dry-run`, non-fastboot mode, or non-interactive stdin, and requires verbatim `UNLOCK TB330FU` confirmation.
