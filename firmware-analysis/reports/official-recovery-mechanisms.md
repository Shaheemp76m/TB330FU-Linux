# Official Lower-Level Boot & Recovery Mechanisms (Stage 13 — Route D)

**Status:** `VERIFIED FROM OFFICIAL DOCUMENTATION` (`genio.mediatek.com` / `support.lenovo.com`) & `VERIFIED FROM FIRMWARE` (`NOT TESTED ON PHYSICAL DEVICE`)

---

## 1. Boot & Recovery Hierarchy (`MT6768`)

```
1. MediaTek BootROM (BROM, immutable SoC ROM, USB PID 0003)
   └─ Checks eFuse (sbc_en=1, daa_en=1, sla_en=1) -> verifies Preloader or auth_sv5.auth + DA
2. Preloader (preloader_barley_row_wifi.bin on mmcblk0boot0/1, USB PID 2000)
   └─ Initializes DRAM/PMIC/eMMC -> loads tee, gz, scp, spmfw, sspm, lk
3. Little Kernel (lk.img on mmcblk0p27/p45)
   ├─ Normal Android Boot: AVB 2.0 via vbmeta -> boot + vendor_boot (frag[0]+frag[2])
   ├─ Recovery Mode: vendor_boot (frag[0]+frag[1]) -> Android recovery + fastbootd
   └─ Fastboot Mode: lk USB fastboot (read-only while locked; write only if unlocked)
```

## 2. Dependency Matrix

- **If Android (`super`/`userdata`) is corrupted:** `lk`, `fastboot`, `recovery` (`vendor_ramdisk01`), and BROM/Preloader all remain functional.
- **If Linux `boot` or `vendor_boot` is invalid:** `lk` `fastboot` and BROM/Preloader remain functional (unless `vendor_boot` `recovery` `frag[1]` is broken, which only affects recovery UI, not `lk` fastboot).
- **If `lk` is damaged:** Normal boot, `recovery`, and `fastboot` are all **lost**. Only **BROM / Preloader** (`BromUSB` via Windows SP Flash Tool / Lenovo Software Fix) can recover the device.
- **If Preloader is damaged:** SoC falls back to **BROM** (`PID 0003`), which requires `DAA` (`auth_sv5.auth` + signed `MTK_AllInOne_DA-resign.bin`) + `SLA` (`SLA_Challenge.dll`).
