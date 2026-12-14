# TB330FU Scatter-File Discrepancy Analysis (Stage 14 — Priority 1)

**Status:** `VERIFIED FROM FIRMWARE` (read-only metadata & text inspection)

---

## 1. Observed Discrepancy

- `firmware/Rescue.cmd` invokes:
  ```bat
  flash_tool.exe -i flash.xml -s %~dp0image\MT6768_Android_scatter.txt
  ```
- However, `MT6768_Android_scatter.txt` **does not exist** anywhere in `firmware/` or `firmware/image/`.
- Instead, `firmware/image/` contains:
  - `MT6768_Android_scatter.t` (`24,976` B, `file`: `data`, SHA-256 `b9c8ec02d408009be132b2b0ddd76b079655e559eb45d37451219504737aec05`)
  - `MT6768_Android_scatter.x` (`42,336` B, `file`: `data`, SHA-256 `4dd00cafcb07814fa2e4f06b87d71078a2177488e0be63cfad15eecb25968e4d`)
  - `MT6768.x` (`2,336` B), `installed-files-ramdisk.t`, `installed-files-vendor.t` (also `data`).

---

## 2. Evidence Table

| Question | Observed Evidence | Classification |
|---|---|---|
| Does `MT6768_Android_scatter.txt` exist in `firmware/`? | **No.** `find firmware/ -iname "*scatter*"` returns only `.t` and `.x` (plus unrelated `dl_without_scatter.xml` / `rb_without_scatter.xml`). | `VERIFIED FROM FIRMWARE` |
| Is `%~dp0image\` relative to `Rescue.cmd`? | **Yes.** `%~dp0` resolves to `firmware/` (`image\` is `firmware/image/`). | `VERIFIED FROM FIRMWARE` |
| Does `Rescue.cmd` decrypt `.t`/`.x` first? | **No.** `Rescue.cmd` is a single line calling `flash_tool.exe` directly. | `VERIFIED FROM FIRMWARE` |
| Does `flash.xml` reference `.t` or `.x`? | **No.** `flash.xml` contains no `<scatter>` tag; scatter is supplied via `-s` on CLI. | `VERIFIED FROM FIRMWARE` |
| Does `flash_tool.exe` normally use `.txt` scatter paths? | **Yes.** `firmware/history.ini` records 9 prior `MT6768_Android_scatter.txt` / `MT6877_Android_scatter.txt` paths from `TB330FU`/`TB330XU` runs. | `VERIFIED FROM FIRMWARE` |
| Why are `.t` / `.x` encrypted binary files? | Likely encrypted/packed for Lenovo's external Software Fix / download wrapper (`.t` = `.txt`, `.x` = `.xml` truncated/encrypted), or archived without the decryption step. | `INFERRED` / `UNKNOWN` |
| Can `Rescue.cmd` run standalone as-is? | **Unlikely / Unverified:** Without `MT6768_Android_scatter.txt` (unless `flash_tool.exe` itself transparently decrypts `.t` via fallback, which is unverified), `Rescue.cmd` references a missing filename. | `INFERRED` / `NOT TESTED` |
