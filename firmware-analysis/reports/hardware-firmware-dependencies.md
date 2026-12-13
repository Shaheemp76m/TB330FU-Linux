# TB330FU Hardware Firmware Blobs & Dependencies (Stage 8B — Priority 6)

**Status:** `ANALYSED` (`26` files extracted from `vendor.img` `/vendor/firmware/` -> [firmware-blobs.json](../inventory/firmware-blobs.json))  
**Note:** Binary strings were scanned directly against all `344` stock vendor `.ko` modules (`vendor_ramdisk00` + `vendor_dlkm`) to verify exact module-to-blob bindings.

---

## 1. Kernel `firmware_class` Search Path

`vendor_boot` DTB `chosen/bootargs` sets:
`firmware_class.path=/vendor/firmware`

---

## 2. Verified Subsystem Firmware Blobs

| Subsystem | Filename | Size (B) | SHA-256 (Prefix) | Confirmed `.ko` Reference / Mechanism |
|---|---|---:|---|---|
| **Wi-Fi (CONNSYS `soc1_0`)** | `WIFI_RAM_CODE_soc1_0_1a_1.bin` | `649,992` | See JSON | `wmt_launcher` / `wlan_drv_gen4m_6768.ko` |
| **Wi-Fi Config / Power** | `wifi.cfg`, `txpowerctrl.cfg` | `193`, `1,355` | See JSON | Directly referenced in `wlan_drv_gen4m_6768.ko` strings |
| **CONNSYS MCU / WMT** | `soc1_0_ram_wifi_1a_1_hdr.bin`, `soc1_0_ram_mcu_1a_1_hdr.bin`, `soc1_0_patch_mcu_1a_1_hdr.bin`, `WMT_SOC.cfg`, `connfem.cfg` | `197,596`, `105,440`, `25,806`, `165`, `0` | See JSON | `WMT_SOC.cfg` directly referenced in `wmt_drv.ko`; loaded via `wmt_loader`/`wmt_launcher` (or `tb330fu-conn`) |
| **Bluetooth (`soc1_0`)** | `soc1_0_ram_bt_1a_1_hdr.bin`, `BT_FW.cfg` | `571,221`, `999` | See JSON | Loaded by MediaTek CONNSYS/WMT stack for `bt_drv_connac1x.ko` |
| **FM Radio (`mt6631`)** | `mt6631_fm_v1_coeff.bin`, `mt6631_fm_v1_patch.bin`, `fm_cust.cfg` | `1,092`, `1,028`, `304` | See JSON | Directly referenced in `fmradio_drv_mt6631.ko` |
| **Touchscreen (Himax BOE)** | `Himax_firmware_boe.bin`, `Himax_mpfw_boe.bin`, `hx_criteria_Barley_boe.csv` | `261,120`, `261,120`, `44,496` | See JSON | Directly referenced in `himax_mmi.ko` |
| **Touchscreen (Novatek BOE/TCL)** | `novatek_ts_fw.bin`, `novatek_ts_mp.bin`, `novatek_ts_tcl_fw.bin`, `novatek_ts_tcl_mp.bin` | `196,608` × 4 | See JSON | Directly referenced in `nvt_36523n.ko` |
| **Touchscreen (Alt)** | `gt1151_default_firmware2.img` | `63,616` | See JSON | Associated with deferred `gt1151.ko` (unused on panel variants) |
| **Audio SmartPA (Quad AW883xx)** | `aw883xx_acf.bin`, `awinic_params.bin`, `fs1801.fsm` | `433,824`, `16,416`, `7,816` | See JSON | `aw883xx_acf.bin` directly referenced in `snd-soc-aw883xx.ko` (loads speaker protection & EQ calibration) |
| **Camera CCU / SCP** | `lib3a.ccu`, `remoteproc_scp` | `38,400`, `32` | See JSON | `lib3a.ccu` referenced in `ccu_isp4.ko`; `remoteproc_scp` config |
| **GPU (`Mali-G52`)** | None in `/vendor/firmware` | — | — | Panfrost & `mali_kbase` v10/r49 Bifrost do **not** require CSF microcontroller firmware (unlike Valhall G610/CSF) |

---

## 3. Licensing & Redistribution Boundary

- All `26` files are proprietary Lenovo / MediaTek / Himax / Novatek / Awinic firmware binaries.
- They must **never** be committed to Git or bundled into public rootfs releases; instead, a documented target-extraction/overlay step installs them into `/vendor/firmware` (matching `firmware_class.path=/vendor/firmware` or `/lib/firmware/updates`) from the device owner's own firmware.
- `cfg80211.ko` additionally requests `regulatory.db` / `regulatory.db.p7s` (`wireless-regdb` Arch Linux ARM package).
