# SP Flash Tool `flash.xml` `FIRMWARE_UPGRADE` & `FormatAll` Risk Analysis (Stage 14 — Priority 3)

**Status:** `VERIFIED FROM FIRMWARE` (read-only XML inspection) — **DO NOT EXECUTE**

---

## 1. Exact `flash.xml` Directives Observed

```xml
<scene>FIRMWARE_UPGRADE</scene>
<format validation="false" physical="false" erase-flag="NormalErase" auto-format="true" auto-format-flag="FormatAll" />
<da-download-all />
<write-memory-item input-mode="FromFile" program-mode="PageOnly" addr-mode="LogicalAddress" address="0x000000001f600000" input-length="0x00000000" part-id="0" is_by_sram="0"></write-memory-item>
```

---

## 2. Risk Analysis

1. **What `FIRMWARE_UPGRADE` + `FormatAll` + `da-download-all` means:**
   - Instructs SP Flash Tool's Download Agent to **format flash regions (`FormatAll`, `validation="false"`)** and **reprogram all downloadable partitions** (`<da-download-all />`).
2. **`userdata` and Calibration Partitions (`nvram`, `nvcfg`, `nvdata`, `protect1`, `protect2`, `persist`):**
   - `userdata`: `firmware/image/userdata.img` (`2.85 MB` sparse image) is present, so **`userdata` is overwritten/erased**.
   - `nvram` / `nvcfg` / `nvdata` / `protect1` / `protect2` / `persist`: Normally in MediaTek SP Flash Tool `FIRMWARE_UPGRADE` mode, partitions marked `is_download: false` or `__NODL_` in the scatter file are backed up/preserved rather than wiped. **HOWEVER**, because `MT6768_Android_scatter.t` / `.x` in `firmware/image/` are **encrypted binary files**, we **cannot independently verify** which partitions are excluded from `FormatAll` (`UNKNOWN`).
3. **Why This Must Not Be Executed Blindly:**
   - Running `Rescue.cmd` / `flash.xml` without first verifying scatter exclusions and official Lenovo service guidance risks **wiping `userdata`** and potentially **damaging unique calibration/NVRAM/Wi-Fi/BT MAC partitions** if `FormatAll` is not scatter-guarded.
   - `flash.xml` is structured as a **full factory/service-center reflash**, not a safe partition-targeted Linux recovery config.
