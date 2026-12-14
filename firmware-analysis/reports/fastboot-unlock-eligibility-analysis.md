# Fastboot & Bootloader Unlock Eligibility Analysis (Stage 14 — Priority 5)

**Status:** `VERIFIED` (ADB device state) / `VERIFIED ON HOST` (`fastboot 37.0.0p1`) / `COMMUNITY-REPORTED` (`Sn Image Auth fail`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. UI Toggle vs. `sys.oem_unlock_allowed` Property

- **Observed ADB State (`VERIFIED`):** `ro.boot.flash.locked=1`, `ro.boot.verifiedbootstate=green`, `ro.boot.vbmeta.device_state=locked`, `sys.oem_unlock_allowed=0`, active slot `_a`.
- **User Observation (`USER-OBSERVED`):** The **OEM unlocking** toggle in Android Developer Options is selectable (not greyed out), and was intentionally left disabled.
- **Why they differ:** In Android, `sys.oem_unlock_allowed` stays `0` until the user enables the toggle (which writes the unlock-ability bit to `frp`/`persistent`). A selectable toggle **does not guarantee** the `lk` bootloader will honor `fastboot flashing unlock`.

## 2. Locked vs. Unlocked Fastboot Capabilities & Lenovo `sn.img`

- **Read-only (`locked=1`):** `fastboot devices`, `fastboot getvar all`, `fastboot getvar is-userspace` are safe read-only protocol queries.
- **Flashing (`locked=1`):** Rejected by `lk`.
- **Unlocking (`COMMUNITY-REPORTED`):** `Grohle/de-roo-m11` (exact build `17.0.502_ST_261010`) and XDA (`4768095`) report `fastboot flashing unlock` does **not** exist/work on `TB330FU` Android 15 `lk`, failing with `Sn Image Auth fail` / `unlock_ability = 0` unless a Lenovo-signed `sn.img` token is flashed (which Lenovo does not publicly issue for this model) or BROM `mtkclient` is used (prohibited by `AI_RULES.md` §3.3).
- **Dependency on `lk`:** If `lk` is damaged, fastboot is completely lost.
