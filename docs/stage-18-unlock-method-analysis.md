# Stage 18 — TB330FU Bootloader Unlock Method Analysis

**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, codename `barley_row_wifi`, MT8786V/N / MT6768)  
**Firmware:** `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` (Android 15 / ZUI 17)  
**Observed State:** `ro.boot.flash.locked=1`, `unlocked: no`, `sys.oem_unlock_allowed=1`, `get_unlock_ability=16777216` (`0x01000000`)  
**Scope:** Research and analysis only. No bootloader unlock, partition modification, `sn.img` generation, or SP Flash Tool execution was performed.

---

## 1. Evidence Classification Summary

| Claim / Method | Classification | Basis / Source |
|---|---|---|
| Stock `lk.img` implements `flashing unlock`, `flashing get_unlock_ability`, AND `sn.img` / token auth (`ERROR: Sn Image Auth fail`, `ERROR: bootloader unlock sn check fail`, `all token received, okay to do unlock`) | **Confirmed from our exact firmware** | Direct read-only `strings` inspection of `firmware/image/lk.img` (`1,319,088` B) |
| Live tablet reports `get_unlock_ability = 16777216` (`0x01000000`) when OEM unlocking is ON, and `0` when OFF | **Confirmed on our physical tablet** | Stage 15B/16/17 read-only `fastboot` & `adb` queries |
| Standard `fastboot flashing unlock` (alone, without `sn.img` / token) fails on TB330FU ZUI 17 (`Sn Image Auth fail` / `unknown command` / `Flashing is not allowed in Lock State`) | **Community-reported (TB330FU-specific) + corroborated by `lk.img` strings** | Lenovo Forums / XDA TB330FU reports + `unlock_fail: verify token` & `ERROR: Sn Image Auth fail` in `firmware/image/lk.img` |
| Official Lenovo/ZUI `sn.img` portal (`zui.com/iunlock`) + `fastboot flash unlock sn.img` | **Confirmed TB330FU-specific official mechanism, with ROW/ZUI 17 delivery/header caveats** | `lk.img` strings (`Invalid unlock image header`, `ERROR: unlock image signature check fail`) + Lenovo ZUI unlock documentation & user reports |
| `mtkclient` BROM `seccfg` unlock (`python mtk.py da seccfg unlock` / `mtk_gui.py` with `MTK_AllInOne_DA-resign.bin`) | **Confirmed TB330FU-specific community workaround (Android 13/14), but unverified/risky on ZUI 17 A15 + violates `AI_RULES.md` §3.3** | `salivo/TB-330FU`, XDA TB330FU guides, `mtkclient` issues noting ZUI 17 / A15 BROM/watchdog patches |
| Generic `fastboot oem unlock` / AOSP non-token unlock | **Demonstrated on other MediaTek/AOSP devices only** | Not valid on Lenovo ZUI `lk` when token verification is enforced |
| Whether `zui.com/iunlock` will issue a valid `sn.img` for our exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` serial number | **Unknown until requested** | Official portal acceptance/email delivery varies by region/build |

---

## 2. Method Comparison for `TB330FU` (`ZUI 17.0.502`, Android 15)

### Method A: Standard `fastboot flashing unlock` (No Token)
- **How it works on generic AOSP:** With `sys.oem_unlock_allowed=1`, `fastboot flashing unlock` displays an on-screen confirmation (`Yes (Volume UP)` / `No (Volume Down)`), erases `userdata`, and sets the unlock flag.
- **What our `firmware/image/lk.img` actually shows:**
  - `lk.img` **does** contain the `flashing unlock` command and the standard confirmation UI strings (`Unlock bootloader?`, `Yes (Volume UP ): Unlock(may void warranty).`).
  - **However**, `lk.img` also contains token/SN verification logic directly alongside `flashing unlock`:
    - `all token received, okay to do unlock`
    - `unlock_fail: verify token %d`
    - `ERROR: Sn Image Auth fail`
    - `ERROR: bootloader unlock sn check fail`
- **Applicability to our firmware:** **Low likelihood of succeeding alone.** While `get_unlock_ability = 16777216` (`0x01000000`, `1 << 24` MSB-shifted boolean) proves the Android OEM-unlock toggle is propagated to `lk`, community reports on TB330FU Android 15 / ZUI 17 indicate `fastboot flashing unlock` without a Lenovo-signed `sn.img` token fails with `Sn Image Auth fail` or token verification errors. (A harmless read-only/aborted check or a single `fastboot flashing unlock` attempt in fastboot will immediately reveal whether `lk` demands a token or accepts Volume Up confirmation—provided we are ready for a factory reset if it *does* accept it.)

### Method B: Official Lenovo/ZUI `sn.img` Portal + Fastboot (`zui.com/iunlock`)
- **How it works:**
  1. Enable **OEM Unlocking** and **USB Debugging** on the tablet (already done: `sys.oem_unlock_allowed=1`).
  2. Obtain the device Serial Number / `Bootloader_SN` (`fastboot oem get_socid` / `adb getprop ro.serialno` / Settings → About tablet).
  3. Submit an official unlock request at `https://www.zui.com/iunlock` (Lenovo/ZUI account required) to receive a device-specific, RSA-signed `sn.img`.
  4. In bootloader fastboot (`fastboot getvar is-userspace` == `no`):
     ```bash
     fastboot flash unlock sn.img
     fastboot oem unlock-go   # or fastboot flashing unlock
     ```
- **Evidence in our `firmware/image/lk.img`:**
  - `lk.img` explicitly implements `sn.img` header, serial-number, and signature verification (`ERROR: unlock image head check fail`, `Invalid unlock image header`, `ERROR: unlock image signature check fail`, `ERROR: bootloader unlock sn check fail`, `ERROR: Sn Image Auth fail`).
- **Known caveats for TB330FU ROW / ZUI 17:**
  - Users report email delivery issues to some providers (e.g., Gmail) and occasional `Invalid unlock image header` / portal rejections on newer ZUI 17 ROW builds.
  - Still, it is the **only official, non-exploit, policy-compliant (`AI_RULES.md` §3.3) unlock path**.

### Method C: MediaTek BROM `seccfg` Unlock (`mtkclient`)
- **How it works (community workaround):**
  - Power off, hold all hardware buttons to enter MediaTek BROM/Preloader mode, and use `bkerler/mtkclient` (often with `MTK_AllInOne_DA-resign.bin`) to directly patch the `seccfg` partition (`da seccfg unlock`).
- **Why this is NOT recommended / BLOCKED here:**
  1. **Security & Governance (`AI_RULES.md` §3.3):** Directly bypassing MediaTek security / modifying `seccfg` via BROM exploits is outside official unlock policy and explicitly prohibited in this stage.
  2. **ZUI 17 / Android 15 fragility:** `lk.img` checks `seccfg_ac_en in preloader is 0x%x, in boot tag is 0x%x` and `Major SECCFG_VALID` / `Bak SECCFG_VALID`; newer ZUI 17 / Android 15 builds have patched BROM/watchdog paths that frequently cause handshake failures or soft-bricks if DA/pre-loader versions mismatch.
  3. **Level 1 Recovery Readiness:** Our Windows Lenovo Software Fix restoration path is **untested (Level 1)**. Modifying `seccfg` via BROM without a verified stock recovery path risks an unrecoverable state if `dm-verity` or `seccfg` validation fails.

---

## 3. Risks of Unlocking

1. **Mandatory Factory Reset:** Unlocking erases `userdata` completely (all apps, accounts, and local files on the tablet).
2. **Verified Boot / AVB State Change:** Bootloader transitions from `VERIFIED_BOOT_STATE=GREEN` to `ORANGE` (`Your device has been unlocked and can't be trusted`), and subsequent custom kernel boots may require disabling AVB verification (`vbmeta`) or signing with a custom key.
3. **Recovery Dependency (Level 1 Risk):** If anything goes wrong during or after unlocking, we do **not** yet have a verified Level 4 Windows Lenovo Software Fix restoration test, and SP Flash Tool (`Rescue.cmd`) is blocked by missing `MT6768_Android_scatter.txt` and `DAA`/`SLA` auth.
4. **OTA & Warranty:** Official OTA updates stop working and warranty may be voided.

---

## 4. Shortest Technically Valid Route & GO / NO-GO Decision

### Recommended Route (Shortest Technically Valid & Compliant Path)
1. **Prerequisite — Verify Recovery First (Recommended Safety Gate):** Confirm Windows Lenovo Software Fix can actually complete a rescue/restore (or at least reach the ready-to-flash state) on `TB330FU` before altering bootloader state.
2. **Step 1 — Request Official `sn.img` Token:** Submit the tablet's serial number / `Bootloader_SN` on Lenovo's official portal (`https://www.zui.com/iunlock`) while OEM unlocking remains enabled (`sys.oem_unlock_allowed=1`).
3. **Step 2 — Unlock via Official Fastboot Flow (Once `sn.img` is obtained & data is backed up):**
   - If `sn.img` is issued: boot to bootloader fastboot (`is-userspace: no`), run `fastboot flash unlock sn.img` followed by `fastboot oem unlock-go` (or `fastboot flashing unlock` via `scripts/unlock-bootloader.sh`).
   - If Lenovo's portal rejects `TB330FU` ROW or does not issue `sn.img`: we may test `fastboot flashing unlock` *only* after explicit owner approval (accepting that it will either reject cleanly with `Sn Image Auth fail` or wipe `userdata` if `lk` unexpectedly allows tokenless unlock).

### GO / NO-GO Decision
- **Decision:** **NO-GO for immediate unlock execution; GO for requesting official `sn.img` from `zui.com/iunlock`.**
- **Rationale:**
  1. `firmware/image/lk.img` confirms `sn.img` / token authentication is compiled into our exact `TB330FU_ROW_OPEN_USER_V5_V_ZUI_17.0.502_ST_261010` bootloader, so `fastboot flashing unlock` alone is unlikely to succeed without `sn.img`.
  2. `mtkclient` `seccfg` patching carries brick/security-mismatch risk on Android 15 / ZUI 17 and violates project safety rules while recovery readiness is still Level 1.
  3. Requesting `sn.img` from `zui.com/iunlock` is completely non-destructive, costs nothing, and directly resolves the single biggest unknown (whether Lenovo issues a signed token for this ROW ZUI 17 unit).
