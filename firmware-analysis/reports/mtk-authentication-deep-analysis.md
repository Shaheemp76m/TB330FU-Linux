# MediaTek SP Flash Tool Authentication Deep Analysis (Stage 14 — Priority 2)

**Status:** `VERIFIED FROM FIRMWARE` & `VERIFIED FROM OFFICIAL DOCUMENTATION` (`genio.mediatek.com`) / `NOT TESTED ON PHYSICAL DEVICE`

---

## 1. Observed Security & Authentication Artifacts

- `firmware/efuse_dump.txt`: `sbc_en = on`, `daa_en = on`, `sla_en = on`, `pl_ar_en = off`, `ac_key = 00000000...`, `sbc_pub_key_hash = BB10F9A2 ...`.
- `firmware/flash.xml`: `<download-agent>MTK_AllInOne_DA-resign.bin</download-agent>`, `<authentication>auth_sv5.auth</authentication>`.
- `firmware/sla.log`: records a local RSA-2048 (`256`-byte) challenge-response test (`SLA version: V01.00!`, `Compare OK!`) using `SLA_Challenge.dll`.

---

## 2. Authentication Evidence Matrix

| Mechanism | Evidence | What It Proves | What Remains Unknown |
|---|---|---|---|
| **SBC** (Secure Boot Control) | `efuse_dump.txt`: `sbc_en = on`, `sbc_pub_key_hash = BB10F9A2...` (`VERIFIED FROM FIRMWARE`) | SoC BootROM enforces cryptographic signature verification on Preloader/images against fused ROTPK (`genio.mediatek.com`). | Whether `flash_tool.exe` accepts all bundled images without external server checks. |
| **DAA** (Download Agent Auth) | `efuse_dump.txt`: `daa_en = on`; `MTK_AllInOne_DA-resign.bin` + `auth_sv5.auth` present (`VERIFIED FROM FIRMWARE`) | BootROM requires a signed `auth_sv5.auth` + signed DA before allowing USB download mode (`genio.mediatek.com`). | Whether `auth_sv5.auth` + `MTK_AllInOne_DA-resign.bin` in `firmware/` successfully authenticates against our exact physical `TB330FU` (`NOT TESTED`). |
| **SLA** (Serial Link Auth) | `efuse_dump.txt`: `sla_en = on`; `SLA_Challenge.dll` + `sla.log` (`Compare OK!`) (`VERIFIED FROM FIRMWARE`) | `SLA_Challenge.dll` implements RSA-2048 challenge-response locally (`V01.00`). | Local `Compare OK!` does **not** prove live BROM handshake with our tablet succeeds or whether an online Lenovo token is also needed (`UNKNOWN` / `NOT TESTED`). |
| **External Authorization** | `history.ini` shows local `D:\ChromeDownload\...` runs; `flash_tool.exe` has `QtNetwork4.dll` (`VERIFIED FROM FIRMWARE`) | Tooling can be invoked from a local directory. | Whether `auth_sv5.auth` / `SLA_Challenge.dll` works completely offline or requires Lenovo service-center network auth (`UNKNOWN`). |
