# Lenovo Software Fix Rescue Verification Analysis (Stage 14 — Priority 4)

**Status:** `VERIFIED FROM OFFICIAL DOCUMENTATION` (general tool) / `COMMUNITY-REPORTED` (`TB330FU`) / `USER-OBSERVED` (Windows launch failure) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Evidence Separation

| Category | Observed Evidence | Source |
|---|---|---|
| **Official Lenovo Documentation** | Software Fix (formerly LMSA) runs on Windows 10/11, supports Lenovo Tablets, requires Lenovo ID + USB drivers, and provides Rescue (reinstalling software; wipes data). | `VERIFIED FROM OFFICIAL DOCUMENTATION` (`support.lenovo.com/cw/en/solutions/ht102605`, `ds101291`) |
| **Official Lenovo App Behavior** | Public docs do **not** publish a per-SKU `TB330FU` rescue matrix (e.g., whether Rescue uses fastboot vs BROM when `lk` is damaged). | `UNKNOWN` from official docs |
| **Community Reports** | `Grohle/de-roo-m11` & YouTube (`vVlUYzZb4YU`) report Software Fix recognizes `TB330FU` and downloads `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`. | `COMMUNITY-REPORTED` |
| **User-Observed Behavior** | Installer failed to launch on a friend's Windows machine (unresolved operational issue). | `USER-OBSERVED` |
| **Engineering Inference** | If Software Fix's Rescue uses fastboot, it requires functioning `lk`; if it invokes MediaTek DA/BROM internally, it could recover damaged `lk`—but neither path is verified on our unit. | `INFERRED` / `NOT TESTED` |

## 2. Conclusion

Lenovo Software Fix is a **credible candidate** for official `TB330FU` restoration, **not** a verified restoration path on our system until it is installed on a compatible Windows 10/11 PC, authenticated with Lenovo ID, confirmed to offer `17.0.502_ST_261010`, and verified to recognize the tablet in a read-only check.
