# TB330FU Kernel Module Dependency Graph (Stage 8B — Priority 2)

**Status:** `DEPENDENCIES VERIFIED` (derived from `modinfo`, `modules.dep`, `modules.load`, and `boot/Module.symvers`)

## 1. Layered Platform Dependency Chain (Verified)

```text
Boot / Debug Substrate:   bootprof.ko -> mrdump.ko -> aee_aed.ko -> monitor_hang.ko
                                 |
MediaTek SoC Substrate:   clk-common.ko -> clk-mt6768.ko -> pinctrl-mtk-v2.ko -> pinctrl-mt6768.ko -> mtk-pmic-wrap.ko -> mtk-scpsys-mt6768.ko
                                 |
   +-----------------------------+-----------------------------+---------------------------+
   |                             |                             |                           |
Storage (eMMC/SD)           Display (DRM)                 USB-C / PHY               Power / Charger
mtk-mmc.ko                  mediatek-drm.ko               musb_hdrc.ko              mt6358_battery.ko
  -> cqhci, rpmb-mtk,         -> drm_display_helper,        -> phy-generic,           -> aee_aed,
     mtk-mmc-dbg, irq-dbg,       drm_dma_helper, mtk-mml,      aee_aed,                pmic_lbat_service
     blocktag                    mtk-cmdq-drv-ext, mtk-smi,    phy-mtk-tphy,        charger_class.ko
                                 mtk_panel_ext, mtk-dvfsrc     aw35615_whole.ko       -> mt6370-charger.ko,
                                                               -> tcpc_class             sc8989x/sgm415xx
```

## 2. Exact `modules.load` Order (`vendor_ramdisk00` — First 35 Early-Boot Modules)

1. `bootprof.ko`
2. `mrdump.ko`
3. `aee_aed.ko`
4. `monitor_hang.ko`
5. `aee_hangdet.ko`
6. `mtk_printk_ctrl.ko`
7. `log_store.ko`
8. `nvmem_mtk-devinfo.ko`
9. `mtk-socinfo.ko`
10. `mtk_wdt.ko`
11. `timer-mediatek.ko`
12. `clk-common.ko`
13. `clk-mt6768.ko`
14. `clk-mt6768-pg.ko`
15. `clkchk-mt6768.ko`
16. `clkdbg-mt6768.ko`
17. `clk-fmeter-mt6768.ko`
18. `device-apc-common-legacy.ko`
19. `device-apc-mt6768.ko`
20. `mtk-scpsys.ko`
21. `mtk-scpsys-mt6768.ko`
22. `mtk-scpsys-bringup.ko`
23. `pd-chk-mt6768.ko`
24. `mt6768_dcm.ko`
25. `mtk_dcm.ko`
26. `pinctrl-mtk-v2.ko`
27. `pinctrl-mt6768.ko`
28. `pinctrl-mtk-common-v2_debug.ko`
29. `i2c-mt65xx.ko`
30. `mtk-pmic-wrap.ko`
31. `mt6397.ko`
32. `mt6358-regulator.ko`
33. `cache-parity.ko`
34. `memory-amms.ko`
35. `mt635x-auxadc.ko`

## 3. High Fan-In / Dependency-Hub Modules Across Stock Firmware

| Partition | Module | Depends Count | Depends List |
|---|---|---:|---|
| `vendor_ramdisk00` | `mediatek-drm.ko` | 26 | mme, mmprofile, mtk-mml, mtk-dvfsrc, mtk-cmdq-drv-ext, mtk_dramc, mtk-smi, leds-mtk, aee_aed, mtk-icc-core, mtk-smi-dbg, mmqos-common, mtk-mmdvfs-debug, mtk_sync, iommu_debug, system_heap, drm_dma_helper, mtk_panel_ext, mtk_disp_notify, clk-common, mrdump, mdp_drv_dummy, mtk-mmdvfs, drm_display_helper, spi_slave, clkbuf |
| `vendor_dlkm` | `MTK_INTERNAL_SPM.ko` | 12 | mrdump, mtk_dramc, aee_aed, mtk_power_gs_v1, mtk_cpuidle, sspm_v1, pinctrl-mtk-common-v2_debug, clk-mt6768, clk-mt6768-pg, mtk_mdpm_v1, musb_hdrc, thermal_monitor |
| `vendor_dlkm` | `mdp_drv_mt6768.ko` | 10 | cmdq_helper_inf, iommu_debug, mtk-icc-core, mtk-cmdq-drv-ext, mtk_sec_heap, system_heap, mmprofile, cmdq-sec-drv, aee_aed, mtk-smi-dbg |
| `vendor_dlkm` | `mtk-vcodec-enc-v1.ko` | 8 | mtk-icc-core, mtk-vcodec-common, mtk-smi-dbg, iommu_gz, mtk_sec_heap, system_heap, mtk-smi, iommu_debug |
| `vendor_dlkm` | `mtk_fpsgo.ko` | 8 | cpufreq_sugov_ext, mtk_perf_ioctl, mediatek-drm, scheduler, powerhal_cpu_ctrl, mtk_cm_mgr, mtk-dvfsrc, ged |
| `vendor_dlkm` | `thermal_monitor.ko` | 8 | aee_aed, mtk_gpufreq_wrapper_legacy, mtk_gpu_hal, mtk_ppm_v3, leds-mtk, connadp, mtk_gpufreq_mt6768, mtk_disp_notify |
| `vendor_dlkm` | `wlan_drv_gen4m_6768.ko` | 8 | emimpu, aee_aed, wmt_chrdev_wifi, cfg80211, connadp, mtk_disp_notify, pmic_lbat_service, wmt_drv |
| `vendor_ramdisk00` | `mmqos-common.ko` | 7 | mtk-smi, mrdump, mtk-icc-core, mtk_dramc, emicen, mtk-mmdvfs, mtk-mmdvfs-debug |
| `vendor_ramdisk00` | `mtk-cmdq-drv-ext.ko` | 7 | irq-dbg, mmprofile, iommu_debug, aee_aed, mtk-smi-dbg, device-apc-mt6765, mrdump |
| `vendor_dlkm` | `mediatek_eem.ko` | 7 | aee_aed, thermal_monitor, mtk_gpufreq_mt6768, CPU_DVFS, mtk_ppm_v3, mcdi, Upower |
| `vendor_dlkm` | `mtk-vcodec-dec-v1.ko` | 7 | mtk-vcodec-common, mtk-icc-core, iommu_gz, system_heap, mtk_sec_heap, mtk-smi-dbg, iommu_debug |
| `vendor_ramdisk00` | `mtk-mmc.ko` | 6 | mtk-mmc-dbg, irq-dbg, rpmb-mtk, cqhci, blocktag, pinctrl-mtk-common-v2_debug |
| `vendor_ramdisk00` | `mtk-mml.ko` | 6 | mtk-cmdq-drv-ext, mmprofile, mtk-icc-core, aee_aed, mtk_sync, system_heap |
| `vendor_ramdisk00` | `nt36523n_dsi_vdo_boe.ko` | 6 | hqsysfs, mtk_panel_ext, hx83102j_dsi_vdo_boe, tps65132_bias, mediatek-drm, nvt_36523n |
| `vendor_ramdisk00` | `nt36523n_dsi_vdo_tcl.ko` | 6 | hqsysfs, mtk_panel_ext, hx83102j_dsi_vdo_boe, tps65132_bias, mediatek-drm, nvt_36523n |
| `vendor_dlkm` | `ged.ko` | 6 | mtk_gpufreq_wrapper_legacy, mtk_gpu_hal, system_heap, mtk_gpu_qos, mediatek-drm, sspm_v1 |
| `vendor_dlkm` | `mtk-vcu.ko` | 6 | aee_aed, mtk-vcodec-common, mtk-cmdq-drv-ext, iommu_gz, cmdq-sec-drv, mtk_sec_heap |
| `vendor_dlkm` | `mtk_perf_common.ko` | 6 | mtk_qos_legacy, mtk-dvfsrc-helper, CPU_DVFS, cpufreq_sugov_ext, blocktag, mtk_gpu_hal |
| `vendor_dlkm` | `mtk_ppm_v3.ko` | 6 | mtk_pbm, mtk_battery_oc_throttling, mtk_low_battery_throttling, mtk_disp_notify, mtk_cpuhp, Upower |
| `vendor_dlkm` | `sensor_probe.ko` | 6 | accel_common, gyro_common, alsps_common, step_counter, situation, fusion |
| `vendor_dlkm` | `wmt_drv.ko` | 6 | connadp, emimpu, aee_aed, mtk_disp_notify, conn_md_drv, btif_drv |
| `vendor_ramdisk00` | `mtk-mmdvfs-debug.ko` | 5 | mtk-mmdvfs-ftrace, mtk-mmdvfs, mtk-smi-dbg, mtk-mmdebug-vcp-stub, clk-common |
| `vendor_dlkm` | `camera_isp_4_t.ko` | 5 | cmdq_helper_inf, cam_qos_4, mtk-smi-dbg, ccu_isp4, archcounter_timesync |
| `vendor_dlkm` | `gz_main_mod.ko` | 5 | gz_tz_system, gz_trusty_mod, gz_ipc_mod, mtk_sec_heap, trusted_mem |
| `vendor_dlkm` | `mali_kbase_mt6768_r49.ko` | 5 | mtk_gpufreq_wrapper_legacy, ged, mtk_gpu_hal, mrdump, emicen |
