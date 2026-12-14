# TB330FU-Linux Physical Device Pre-Flight Checklist (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (read-only pre-flight) / Flashing `BLOCKED` (`NO-GO`)

1. **Identity Verified:** `TB330FU` (`barley_row_wifi`), `MT8786V/N` (`mt6768`), Android `15`, build `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010`, kernel `6.6.118-android15-8-gf9c84f40b6ba-ab14657223-4k`.
2. **Bootloader / AVB State:** `ro.boot.flash.locked=1`, `verifiedbootstate=green`, `ro.boot.slot_suffix=_a`, `sys.oem_unlock_allowed=0`.
3. **Host-Side Artifacts Ready (`build/release/SHA256SUMS`):** `Image` (`35M`), `boot.img` (`14.8M` v4), `vendor_boot-tb330fu-linux.img` (`26.7M` v4), `stage1.cpio.lz4` (`1.7M`), `archarm-rootfs.ext4` (`2.5G`, `UUID=7b330f01-a111-4000-8000-000000000001`, `346` `.ko`s + `26` FW blobs).
4. **Blocking Gates Before Any Write:** Level 4 Windows Software Fix verification + official bootloader unlock eligibility + explicit `AI_RULES.md` §3.2 approval.
