# Issue: Native Wi-Fi Bring-Up (`wlan_drv_gen4m_6768` / WMT / CONNAC 1.x)

**Status:** Blocked at WMT / STP initialization (`wlan0` not yet created)  
**Target:** Lenovo Tab M11 (`TB330FU`, `barley_row_wifi`, MT8786V/N / MT6768, kernel `6.6.118-android15-8-g0393b5aebcd1-4k`)

---

## 1. Summary

All 12 required Wi-Fi kernel modules now load cleanly on the physical tablet, and `wmtd_thread` starts, but powering on Wi-Fi by writing `1` to `/dev/wmtWifi` fails with `Input/output error` (`WMT-CORE: no hif info!` and `g_pdev is NULL`). As a result, `wlan0` is not yet created.

---

## 2. What Was Tried & Resolved

### 2.1 `rfkill.ko` Protected Symbol Rejection (`-EACCES`)
- **Symptom:** Loading standalone `rfkill.ko` failed with `Permission denied` and `dmesg`:
  `rfkill: exports protected symbol rfkill_alloc`
- **Root cause:** Android GKI (`abi_gki_protected_exports_aarch64`) blocks unsigned out-of-tree modules from exporting `rfkill_alloc`.
- **Fix:** Bundled `rfkill_core.c` (`-include noexport.h` to strip `EXPORT_SYMBOL*`) directly into `kernel-modules/cfg80211/` (`cfg80211.ko`), invoking `rfkill_init()` / `rfkill_exit()` from `cfg80211_init()` / `cfg80211_exit()`.

### 2.2 `wiphy_new_nm` Symbol CRC Mismatch (`-EINVAL`)
- **Symptom:** Loading `wlan_drv_gen4m_6768.ko` failed with `Invalid parameters` and `dmesg`:
  `wlan_drv_gen4m_6768: disagrees about version of symbol wiphy_new_nm` (`0x8137a428` expected vs `0xa7bf043c` exported).
- **Root cause:** `cfg80211.ko` was built without `CONFIG_NL80211_TESTMODE=1`, changing `struct cfg80211_ops` / `wiphy_new_nm` CRC.
- **Fix:** Rebuilt `cfg80211.ko` with `-DCONFIG_CFG80211_MODULE=1 -DCONFIG_NL80211_TESTMODE=1`. `Module.symvers` confirmed `0x8137a428 wiphy_new_nm`.
- **Result:** All 12 modules loaded cleanly on the tablet:
  `cfg80211.ko` → `pmic_lbat_service.ko` → `pmic_lvsys_notify.ko` → `mtk_low_battery_throttling.ko` → `connadp.ko` → `conn_md_drv.ko` → `btif_drv.ko` → `emimpu.ko` → `mtk_disp_notify.ko` → `wmt_drv.ko` → `wmt_chrdev_wifi.ko` → `wlan_drv_gen4m_6768.ko` (`initWlan::End`).

---

## 3. Current Blocker: `/dev/wmtWifi` Returns `Input/output error`

1. **Initial attempt (`echo 1 > /dev/wmtWifi`):**
   Failed with `Queue is NULL, name: wmtd_thread` / `wmtd_worker_thread` because `WMT_init()` had not been triggered via `/dev/wmtdetect`.
2. **Triggering `/dev/wmtdetect` (`build/stage27/wmt_init.c`):**
   - `ioctl(fd, 0x40047701, 0x6768)` (`SET_CHIP_ID`) returned `0` (`chipid(26472)`).
   - `ioctl(fd, 0x80047703, 0x6768)` (`WMT_init`) returned `0`, started `wmtd_thread`, and created `/dev/stpwmt` (`190, 0`).
3. **Subsequent `echo 1 > /dev/wmtWifi`:**
   Still failed with `Input/output error` and `dmesg`:
   - `[WMT-CORE][E]wmt_core_stp_init(800):WMT-CORE: no hif info!`
   - `[WMT-CONSYS-HW][I]mtk_wcn_get_consys_ic_ops:g_pdev is NULL`
4. **Device & `/dev/stpwmt` observations:**
   - `/sys/bus/platform/devices/18002000.consys/` (`of:NconsysT(null)Cmediatek,mt6768-consys`, `waiting_for_supplier=0`) has no bound `driver` symlink.
   - `build/stage27/wmt_stp_init.c` probes on `/dev/stpwmt` (`0x4004a005`, `5`, `0x4008a005`) returned `-ENOENT` or `-EINVAL`.

---

## 4. Next Steps

1. Inspect `tb330fu-ubuntu` or extracted stock `vendor` (`init.mt6768.rc` / `wmt_launcher`) to determine the exact `/dev/stpwmt` ioctl sequence for BTIF HIF setup and why `18002000.consys` is not binding.
2. Implement the exact `wmt_launcher` initialization sequence, verify `echo 1 > /dev/wmtWifi` creates `wlan0`, and then configure `iwd` + `systemd-networkd` DHCP on `wlan0`.
