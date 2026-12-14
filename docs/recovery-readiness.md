# TB330FU-Linux Recovery Readiness Summary (Stage 16)

**Current Level:** **Level 1** (Candidate tools identified; **Level 0** stock firmware inventory complete) — **Physical Flashing `NO-GO`**

## What Is Known
- **Stock Firmware Archive (`VERIFIED FROM FIRMWARE`):** `110` files (~`11 GiB`) in `firmware/` matching `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (`S2003138_261010_ROW`, `rollback_index=0`), with SHA-256 recorded in `firmware-analysis/inventory/checksums.sha256`.
- **Lenovo Software Fix (`USER-OBSERVED`):** Previously recognized `TB330FU`, displayed `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010.zip`, and initiated download.
- **Fastboot (`VERIFIED`):** `0e8d:201c` works read-only; `unlock_ability = 16777216` when OEM unlocking is ON (`unlocked: no`).

## What Remains Unverified (Blockers to Level 4/5)
1. **Lenovo Software Fix actual restoration:** Device recognition & download initiated, but rescuing an unbootable/modified tablet is `NOT TESTED`.
2. **SP Flash Tool (`firmware/flash_tool.exe`):** `Rescue.cmd` references missing `MT6768_Android_scatter.txt` (only encrypted `.t`/`.x` exist); `flash.xml` uses `FormatAll` with unverified partition exclusions; `DAA`/`SLA` live handshake is `NOT TESTED`. **Do not execute.**
3. **Fastboot `flashing unlock`:** `unlock_ability = 16777216` is promising, but actual `fastboot flashing unlock` behavior (`sn.img` vs clean unlock) is `NOT TESTED`.
