# TB330FU Stock Kernel Modules — Full Deep Analysis (Stage 8B — Priority 2)
**Status:** `VERIFIED FROM FIRMWARE` (`ANALYSED` via `modinfo`, `modprobe --dump-modversions`, `llvm-nm`, and `upstream/kernel-common` lookup)
**Inventory Files:** [kernel-modules.json](../inventory/kernel-modules.json), [kernel-modules.csv](../inventory/kernel-modules.csv)

## 1. Corpus Overview
- **`vendor_ramdisk00`:** `171` `.ko` modules (`151` in `modules.load`, `165` in `modules.load.recovery`, `20` recovery-only/non-early-load)
- **`vendor_dlkm`:** `173` `.ko` modules (`155` in `modules.load`, `18` dynamic/deferred HAL-loaded)
- **`system_dlkm`:** `78` signed GKI `.ko` modules (`gf9c84f40b6ba-ab14657223-4k`)
- **Total Analyzed:** `422` `.ko` modules (`0` unresolved/mismatched CRCs against `boot/Module.symvers` + module exports)

## 2. `vendor_ramdisk00` Early-Boot Modules (171 Modules)

### Boot and storage (11)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `blocktag.ko` | `blocktag` | `GPL` | 187824 | 92 | 58 | mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `bootprof.ko` | `bootprof` | `GPL v2` | 36144 | 37 | 4 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cqhci.ko` | `cqhci` | `GPL v2` | 45792 | 42 | 6 | blocktag | — | source candidate (drivers/mmc/host/cqhci.h) |
| `mtk-mmc-dbg.ko` | `mtk_mmc_dbg` | `GPL v2` | 66032 | 46 | 21 | pinctrl-mtk-common-v2_debug, blocktag, mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mmc-wp.ko` | `mtk_mmc_wp` | `GPL v2` | 16880 | 14 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mmc.ko` | `mtk_mmc` | `GPL v2` | 117944 | 144 | 10 | mtk-mmc-dbg, irq-dbg, rpmb-mtk, cqhci, blocktag, pinctrl-mtk-common-v2_debug | mediatek,mt8135-mmc, mediatek,mt8173-mmc | compat match (mediatek,mt8135-mmc in drivers/mmc/host/mtk-sd.c) |
| `pidmap.ko` | `pidmap` | `GPL` | 22448 | 25 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `rpmb-mtk.ko` | `rpmb_mtk` | `GPL v2` | 94224 | 77 | 19 | ufs-mediatek-mod-ise, rpmb, mcDrvModule-ffa | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `rpmb.ko` | `rpmb` | `GPL` | 26232 | 24 | 11 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ufs-mediatek-dbg.ko` | `ufs_mediatek_dbg` | `GPL v2` | 71136 | 62 | 12 | aee_aed, irq-dbg, mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ufs-mediatek-mod.ko` | `ufs_mediatek_mod` | `GPL v2` | 158248 | 206 | 38 | ufs-mediatek-dbg, irq-dbg, blocktag, rpmb | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Display and graphics (19)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `cmdq-platform-mt6768.ko` | `cmdq_platform_mt6768` | `GPL v2` | 15208 | 3 | 11 | mtk-cmdq-drv-ext | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cmdq_helper_inf.ko` | `cmdq_helper_inf` | `GPL` | 18456 | 5 | 13 | mtk-cmdq-drv-ext | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `drm_display_helper.ko` | `drm_display_helper` | `GPL and additional rights` | 273512 | 91 | 152 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `drm_dma_helper.ko` | `drm_dma_helper` | `GPL` | 30160 | 39 | 14 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hx83102j_dsi_vdo_boe.ko` | `hx83102j_dsi_vdo_boe` | `GPL v2` | 121744 | 42 | 5 | hqsysfs, mtk_panel_ext, tps65132_bias, himax_mmi | hx83102j_dsi_vdo_boe_drv,lcm | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `iommu_secure.ko` | `iommu_secure` | `GPL v2` | 46344 | 6 | 6 | — | mediatek,common-disp-iommu-bank1, mediatek,common-disp-iommu-bank2 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `leds-mtk-disp.ko` | `leds_mtk_disp` | `GPL` | 19808 | 17 | 0 | mediatek-drm, mtk_panel_ext, leds-mtk | mediatek,disp-leds, mediatek,disp-conn-leds | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `leds-mtk-pwm.ko` | `leds_mtk_pwm` | `GPL` | 17376 | 15 | 0 | leds-mtk, mediatek-drm | mediatek,pwm-leds | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `leds-mtk.ko` | `leds_mtk` | `GPL` | 49416 | 49 | 17 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mediatek-drm.ko` | `mediatek_drm` | `GPL v2` | 9541312 | 575 | 1920 | mme, mmprofile, mtk-mml, mtk-dvfsrc, mtk-cmdq-drv-ext, mtk_dramc, mtk-smi, leds-mtk, aee_aed, mtk-icc-core, mtk-smi-dbg, mmqos-common, mtk-mmdvfs-debug, mtk_sync, iommu_debug, system_heap, drm_dma_helper, mtk_panel_ext, mtk_disp_notify, clk-common, mrdump, mdp_drv_dummy, mtk-mmdvfs, drm_display_helper, spi_slave, clkbuf | mediatek,mt2701-mmsys, mediatek,mt2712-display | compat match (mediatek,mt2701-mmsys in drivers/soc/mediatek/mtk-mmsys.c) |
| `mtk-cmdq-drv-ext.ko` | `mtk_cmdq_drv_ext` | `GPL v2` | 491712 | 142 | 306 | irq-dbg, mmprofile, iommu_debug, aee_aed, mtk-smi-dbg, device-apc-mt6765, mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mml.ko` | `mtk_mml` | `GPL` | 1884504 | 253 | 387 | mtk-cmdq-drv-ext, mmprofile, mtk-icc-core, aee_aed, mtk_sync, system_heap | mediatek,mt6893-mml_sys, mediatek,mt6899-mmlsys0 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_disp_notify.ko` | `mtk_disp_notify` | `GPL v2` | 17152 | 5 | 9 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_mdpm_v1.ko` | `mtk_mdpm_v1` | `GPL` | 31192 | 18 | 12 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_panel_ext.ko` | `mtk_panel_ext` | `GPL v2` | 18176 | 6 | 12 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_sync.ko` | `mtk_sync` | `GPL` | 21608 | 29 | 5 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nt36523n_dsi_vdo_boe.ko` | `nt36523n_dsi_vdo_boe` | `GPL v2` | 187632 | 43 | 4 | hqsysfs, mtk_panel_ext, hx83102j_dsi_vdo_boe, tps65132_bias, mediatek-drm, nvt_36523n | nt36523n_dsi_vdo_boe_drv,lcm | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nt36523n_dsi_vdo_tcl.ko` | `nt36523n_dsi_vdo_tcl` | `GPL v2` | 103368 | 43 | 4 | hqsysfs, mtk_panel_ext, hx83102j_dsi_vdo_boe, tps65132_bias, mediatek-drm, nvt_36523n | nt36523n_dsi_vdo_tcl_drv,lcm | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pwm-mtk-disp.ko` | `pwm_mtk_disp` | `GPL v2` | 30736 | 32 | 0 | — | mediatek,mt2701-disp-pwm, mediatek,mt6595-disp-pwm | compat match (mediatek,mt2701-disp-pwm in drivers/pwm/pwm-mtk-disp.c) |

### Input (4)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `i2c-hid.ko` | `i2c_hid` | `GPL` | 67976 | 68 | 36 | hq_kallsyms | hid-over-i2c | source candidate (drivers/hid/i2c-hid/i2c-hid.h) |
| `mtk-kpd.ko` | `mtk_kpd` | `GPL` | 25816 | 39 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mmdvfs-ftrace.ko` | `mtk_mmdvfs_ftrace` | `GPL` | 37736 | 16 | 5 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nvt_36523n.ko` | `nvt_36523n` | `GPL` | 466736 | 111 | 65 | hqsysfs, mtk_disp_notify, i2c-hid | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### MediaTek platform (45)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `aee_aed.ko` | `aee_aed` | `GPL` | 138544 | 130 | 29 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `aee_hangdet.ko` | `aee_hangdet` | `GPL` | 104488 | 94 | 25 | mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `aee_rs.ko` | `aee_rs` | `GPL` | 16872 | 20 | 1 | aee_aed, mediatek-drm | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clk-common.ko` | `clk_common` | `GPL` | 248168 | 113 | 107 | aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clk-mt6768-pg.ko` | `clk_mt6768_pg` | `GPL` | 135552 | 27 | 46 | clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clk-mt6768.ko` | `clk_mt6768` | `GPL` | 123328 | 22 | 35 | clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clkbuf.ko` | `clkbuf` | `GPL v2` | 182200 | 42 | 55 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clkchk-mt6768.ko` | `clkchk_mt6768` | `GPL` | 28704 | 14 | 3 | clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `clkdbg-mt6768.ko` | `clkdbg_mt6768` | `GPL` | 27440 | 13 | 1 | clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `dbg_error_flag.ko` | `dbg_error_flag` | `GPL` | 38840 | 29 | 3 | mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `device-apc-common-legacy.ko` | `device_apc_common_legacy` | `GPL` | 49552 | 38 | 10 | aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `device-apc-mt6768.ko` | `device_apc_mt6768` | `GPL` | 40152 | 9 | 2 | device-apc-common-legacy | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `emi-dummy.ko` | `emi_dummy` | `GPL` | 12672 | 2 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `emicen.ko` | `emicen` | `GPL` | 19320 | 14 | 5 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `emictrl.ko` | `emictrl` | `GPL` | 29512 | 25 | 6 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `emiisu.ko` | `emiisu` | `GPL` | 25080 | 36 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `emimpu.ko` | `emimpu` | `GPL` | 51968 | 48 | 15 | aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `i2c-mt65xx.ko` | `i2c_mt65xx` | `GPL v2` | 69800 | 57 | 4 | pinctrl-mtk-common-v2_debug | mediatek,mt2712-i2c, mediatek,mt6577-i2c | compat match (mediatek,mt2712-i2c in drivers/i2c/busses/i2c-mt65xx.c) |
| `iommu_debug.ko` | `iommu_debug` | `GPL v2` | 428288 | 50 | 21 | aee_aed, mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `iommu_test.ko` | `iommu_test` | `GPL v2` | 9992 | 1 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `irq-dbg.ko` | `irq_dbg` | `GPL v2` | 14592 | 9 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `log_store.ko` | `log_store` | `GPL` | 37712 | 37 | 14 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mmqos-common.ko` | `mmqos_common` | `GPL` | 233648 | 124 | 59 | mtk-smi, mrdump, mtk-icc-core, mtk_dramc, emicen, mtk-mmdvfs, mtk-mmdvfs-debug | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mmqos-mt6768.ko` | `mmqos_mt6768` | `GPL v2` | 18960 | 5 | 0 | mmqos-common | mediatek,mt6768-mmqos | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `monitor_hang.ko` | `monitor_hang` | `GPL` | 69680 | 88 | 22 | mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mrdump.ko` | `mrdump` | `GPL` | 138848 | 79 | 127 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt6768_dcm.ko` | `mt6768_dcm` | `GPL` | 47608 | 15 | 87 | mtk_dcm | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-smi-dbg.ko` | `mtk_smi_dbg` | `GPL v2` | 107016 | 77 | 35 | mtk-smi, emicen | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-smi.ko` | `mtk_smi` | `GPL v2` | 320968 | 62 | 29 | aee_aed | — | source candidate (drivers/memory/mtk-smi.c) |
| `mtk-socinfo.ko` | `mtk_socinfo` | `GPL v2` | 12320 | 9 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_dcm.ko` | `mtk_dcm` | `GPL v2` | 25824 | 11 | 13 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_dramc.ko` | `mtk_dramc` | `GPL v2` | 38376 | 21 | 5 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_iommu.ko` | `mtk_iommu` | `GPL v2` | 113304 | 103 | 2 | iommu_secure, mtk_iommu_util, mtk-smi-dbg, iommu_debug | — | source candidate (drivers/iommu/mtk_iommu.c) |
| `mtk_iommu_util.ko` | `mtk_iommu_util` | `GPL` | 11312 | 1 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_printk_ctrl.ko` | `mtk_printk_ctrl` | `GPL` | 22136 | 22 | 7 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_wdt.ko` | `mtk_wdt` | `GPL` | 25936 | 29 | 0 | — | mediatek,mt2712-wdt, mediatek,mt6589-wdt | compat match (mediatek,mt2712-wdt in drivers/watchdog/mtk_wdt.c) |
| `nvmem_mtk-devinfo.ko` | `nvmem_mtk_devinfo` | `GPL v2` | 15360 | 10 | 0 | — | mediatek,devinfo | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pinctrl-mt6768.ko` | `pinctrl_mt6768` | `GPL v2` | 95824 | 8 | 0 | pinctrl-mtk-v2 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pinctrl-mtk-common-v2_debug.ko` | `pinctrl_mtk_common_v2_debug` | `GPL v2` | 29168 | 30 | 3 | pinctrl-mtk-v2 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pinctrl-mtk-v2.ko` | `pinctrl_mtk_v2` | `GPL v2` | 112224 | 64 | 42 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `spi-mt65xx.ko` | `spi_mt65xx` | `GPL v2` | 66280 | 76 | 5 | irq-dbg | mediatek,mt2701-spi, mediatek,mt2712-spi | compat match (mediatek,mt2701-spi in drivers/spi/spi-mt65xx.c) |
| `spi_slave.ko` | `spi_slave` | `GPL` | 29536 | 21 | 7 | — | mediatek,spi_slave | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `syscon-reboot-mode.ko` | `syscon_reboot_mode` | `GPL v2` | 14672 | 9 | 0 | reboot-mode | syscon-reboot-mode | source candidate (drivers/power/reset/syscon-reboot-mode.c) |
| `timer-mediatek.ko` | `timer_mediatek` | `GPL v2` | 23696 | 26 | 0 | — | — | source candidate (drivers/clocksource/timer-mediatek.c) |
| `tps65132_bias.ko` | `tps65132_bias` | `GPL` | 16960 | 10 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Other (35)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `8250_mtk.ko` | `8250_mtk` | `GPL` | 115904 | 96 | 44 | mtk-uart-apdma | mediatek,mt6577-uart, mediatek,mt6985-uart | compat match (mediatek,mt6577-uart in drivers/tty/serial/8250/8250_mtk.c) |
| `adapter_class.ko` | `adapter_class` | `GPL` | 26312 | 19 | 18 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `arm_dsu_pmu.ko` | `arm_dsu_pmu` | `GPL v2` | 33528 | 35 | 0 | — | arm,dsu-pmu | compat match (arm,dsu-pmu in drivers/perf/arm_dsu_pmu.c) |
| `aw35615_whole.ko` | `aw35615_whole` | `GPL` | 294680 | 77 | 332 | tcpc_class, mm8013 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cache-parity.ko` | `cache_parity` | `GPL v2` | 44048 | 51 | 0 | aee_aed, mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `extdev_io_class.ko` | `extdev_io_class` | `GPL` | 22496 | 26 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `himax_mmi.ko` | `himax_mmi` | `GPL` | 748976 | 119 | 336 | hqsysfs, i2c-hid, mtk_disp_notify | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_kallsyms.ko` | `hq_kallsyms` | `GPL v2` | 13776 | 6 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_mii.ko` | `hq_mii` | `GPL` | 20312 | 7 | 10 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_smsc.ko` | `hq_smsc` | `GPL` | 30888 | 25 | 7 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hqsys_misc.ko` | `hqsys_misc` | `GPL` | 13968 | 6 | 6 | hqsysfs | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hqsys_pcba.ko` | `hqsys_pcba` | `GPL` | 18856 | 11 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hqsysfs.ko` | `hqsysfs` | `GPL` | 39168 | 23 | 7 | mm8013, hqsys_pcba | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `load_track.ko` | `load_track` | `GPL` | 21056 | 20 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mcDrvModule.ko` | `mcDrvModule` | `GPL v2` | 302120 | 128 | 194 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `memory-amms.ko` | `memory_amms` | `GPL` | 19648 | 15 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mme.ko` | `mme` | `GPL` | 56616 | 43 | 22 | mrdump | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mmprofile.ko` | `mmprofile` | `GPL` | 96792 | 47 | 21 | aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt6577_auxadc.ko` | `mt6577_auxadc` | `GPL v2` | 33184 | 46 | 0 | — | mediatek,mt2701-auxadc, mediatek,mt2712-auxadc | compat match (mediatek,mt2701-auxadc in drivers/iio/adc/mt6577_auxadc.c) |
| `mtk-cqdma.ko` | `mtk_cqdma` | `GPL v2` | 36440 | 66 | 0 | — | mediatek,cqdma, mediatek,mt6853-cqdma | source candidate (drivers/dma/mediatek/mtk-cqdma.c) |
| `mtk-mmdebug-vcp-stub.ko` | `mtk_mmdebug_vcp_stub` | `GPL` | 11360 | 1 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mmdvfs-debug.ko` | `mtk_mmdvfs_debug` | `GPL` | 47296 | 52 | 6 | mtk-mmdvfs-ftrace, mtk-mmdvfs, mtk-smi-dbg, mtk-mmdebug-vcp-stub, clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mmdvfs.ko` | `mtk_mmdvfs` | `GPL` | 48304 | 47 | 13 | mmprofile, mtk-smi-dbg | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-uart-apdma.ko` | `mtk_uart_apdma` | `GPL v2` | 68512 | 72 | 24 | — | mediatek,mt6577-uart-dma, mediatek,mt2712-uart-dma | compat match (mediatek,mt6577-uart-dma in drivers/dma/mediatek/mtk-uart-apdma.c) |
| `mtk_cpuhp.ko` | `mtk_cpuhp` | `GPL` | 21368 | 29 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_cpuidle.ko` | `mtk_cpuidle` | `GPL v2` | 15120 | 8 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pd-chk-mt6768.ko` | `pd_chk_mt6768` | `GPL` | 22024 | 8 | 7 | clk-common, clkchk-mt6768 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `perf_helper.ko` | `perf_helper` | `GPL` | 17008 | 23 | 2 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `phy-mtk-tphy.ko` | `phy_mtk_tphy` | `GPL v2` | 62664 | 63 | 0 | — | mediatek,mt2701-u3phy, mediatek,mt2712-u3phy | compat match (mediatek,mt2701-u3phy in drivers/phy/mediatek/phy-mtk-tphy.c) |
| `reboot-mode.ko` | `reboot_mode` | `GPL v2` | 16864 | 16 | 4 | — | — | source candidate (drivers/power/reset/reboot-mode.c) |
| `sample_module.ko` | `sample_module` | `GPL` | 10728 | 2 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sec-rng.ko` | `sec_rng` | `GPL` | 17912 | 20 | 1 | — | arm,sec-rng | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sec.ko` | `sec` | `GPL v2` | 48520 | 41 | 53 | — | — | source candidate (drivers/crypto/hisilicon/sec2/sec.h) |
| `system_heap.ko` | `system_heap` | `GPL` | 144216 | 105 | 54 | — | — | source candidate (drivers/dma-buf/heaps/system_heap.c) |
| `uload_ind.ko` | `uload_ind` | `GPL` | 46344 | 38 | 3 | load_track | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Power and sensors (39)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `charger_class.ko` | `charger_class` | `GPL` | 78008 | 20 | 97 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `dvfsrc-opp-mt6768.ko` | `dvfsrc_opp_mt6768` | `GPL v2` | 10896 | 6 | 0 | mtk_dramc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mm8013.ko` | `mm8013` | `GPL v2` | 84616 | 41 | 36 | tcpc_class | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt6358-regulator.ko` | `mt6358_regulator` | `GPL` | 57696 | 34 | 0 | — | — | source candidate (drivers/regulator/mt6358-regulator.c) |
| `mt6358_battery.ko` | `mt6358_battery` | `GPL` | 627824 | 104 | 223 | aee_aed, pmic_lbat_service | mediatek,mt6358-gauge | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt635x-auxadc.ko` | `mt635x_auxadc` | `GPL v2` | 49472 | 37 | 3 | — | mediatek,mt6357-auxadc, mediatek,mt6358-auxadc | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt6370-adc.ko` | `mt6370_adc` | `GPL v2` | 19184 | 19 | 0 | — | mediatek,mt6370-adc | compat match (mediatek,mt6370-adc in drivers/mfd/mt6370.c) |
| `mt6370-charger.ko` | `mt6370_charger` | `GPL v2` | 119776 | 83 | 0 | charger_class | mediatek,mt6370-charger | compat match (mediatek,mt6370-charger in drivers/power/supply/mt6370-charger.c) |
| `mt6370-regulator.ko` | `mt6370_regulator` | `GPL v2` | 23976 | 26 | 0 | — | — | source candidate (drivers/regulator/mt6370-regulator.c) |
| `mt6370.ko` | `mt6370` | `GPL v2` | 25248 | 18 | 0 | — | mediatek,mt6370 | compat match (mediatek,mt6370 in drivers/mfd/mt6370.c) |
| `mt6397.ko` | `mt6397` | `GPL` | 75032 | 32 | 2 | — | mediatek,mt6323, mediatek,mt6357 | compat match (mediatek,mt6323 in drivers/soc/mediatek/mtk-pmic-wrap.c) |
| `mtk-dvfsrc-regulator.ko` | `mtk_dvfsrc_regulator` | `GPL v2` | 40240 | 17 | 0 | mtk-dvfsrc | mediatek,mt8183-dvfsrc, mediatek,mt8192-dvfsrc | compat match (mediatek,mt8183-dvfsrc in drivers/regulator/mtk-dvfsrc-regulator.c) |
| `mtk-dvfsrc.ko` | `mtk_dvfsrc` | `GPL v2` | 98504 | 56 | 9 | scpsys-dummy | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-emi.ko` | `mtk_emi` | `GPL v2` | 34144 | 22 | 0 | mtk-dvfsrc | mediatek,mt6873-dvfsrc, mediatek,mt6853-dvfsrc | compat match (mediatek,mt6873-dvfsrc in drivers/regulator/mtk-dvfsrc-regulator.c) |
| `mtk-pmic-keys.ko` | `mtk_pmic_keys` | `GPL v2` | 28112 | 37 | 3 | — | mediatek,mt6359p-keys, mediatek,mt6397-keys | compat match (mediatek,mt6397-keys in drivers/input/keyboard/mtk-pmic-keys.c) |
| `mtk-pmic-wrap.ko` | `mtk_pmic_wrap` | `GPL v2` | 135416 | 39 | 11 | aee_aed | mediatek,mt2701-pwrap, mediatek,mt6739-pwrap | compat match (mediatek,mt2701-pwrap in drivers/soc/mediatek/mtk-pmic-wrap.c) |
| `mtk-scpsys-bringup.ko` | `mtk_scpsys_bringup` | `GPL` | 14736 | 11 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-scpsys-mt6768.ko` | `mtk_scpsys_mt6768` | `GPL` | 23680 | 8 | 0 | scpsys-dummy | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-scpsys.ko` | `mtk_scpsys` | `GPL` | 124664 | 57 | 6 | clk-common | — | source candidate (drivers/pmdomain/mediatek/mtk-scpsys.c) |
| `mtk_battery_manager.ko` | `mtk_battery_manager` | `GPL` | 73496 | 55 | 36 | — | mediatek,battery_manager | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_battery_oc_throttling.ko` | `mtk_battery_oc_throttling` | `GPL` | 43296 | 38 | 11 | — | mediatek,mt6357-battery_oc_throttling, mediatek,mt6358-battery_oc_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_charger_algorithm_class.ko` | `mtk_charger_algorithm_class` | `GPL` | 26776 | 19 | 17 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_charger_framework.ko` | `mtk_charger_framework` | `GPL` | 273816 | 149 | 47 | charger_class, mtk_charger_algorithm_class, adapter_class, tcpc_class | mediatek,charger | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_chg_type_det.ko` | `mtk_chg_type_det` | `GPL` | 25000 | 35 | 0 | charger_class, tcpc_class, mtk_pd_adapter | mediatek,mtk_ctd | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_dynamic_loading_throttling.ko` | `mtk_dynamic_loading_throttling` | `GPL` | 34000 | 40 | 6 | — | mediatek,mt6357-dynamic_loading_throttling, mediatek,mt6358-dynamic_loading_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_hvbpc.ko` | `mtk_hvbpc` | `GPL` | 153120 | 76 | 37 | mtk_charger_algorithm_class, adapter_class, charger_class, mtk_charger_framework | mediatek,charger,hvbp | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_low_battery_throttling.ko` | `mtk_low_battery_throttling` | `GPL` | 83072 | 60 | 8 | pmic_lbat_service, pmic_lvsys_notify | mediatek,low_battery_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pbm.ko` | `mtk_pbm` | `GPL` | 51136 | 55 | 12 | mtk_dynamic_loading_throttling, mtk_mdpm_v1 | mediatek,pbm | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pep.ko` | `mtk_pep` | `GPL` | 54832 | 34 | 26 | mtk_charger_algorithm_class, charger_class, mtk_charger_framework | mediatek,charger,pe | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pep20.ko` | `mtk_pep20` | `GPL` | 75192 | 49 | 36 | mtk_charger_algorithm_class, mtk_charger_framework, charger_class | mediatek,charger,pe2 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pep40.ko` | `mtk_pep40` | `GPL` | 90760 | 56 | 58 | mtk_charger_algorithm_class, charger_class, adapter_class, mtk_charger_framework | mediatek,charger,pe4 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pep50.ko` | `mtk_pep50` | `GPL` | 160776 | 74 | 33 | mtk_charger_algorithm_class, adapter_class, charger_class, mtk_charger_framework | mediatek,charger,pe5 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pep50p.ko` | `mtk_pep50p` | `GPL` | 159904 | 78 | 37 | mtk_charger_algorithm_class, adapter_class, charger_class, mtk_charger_framework | mediatek,charger,pe5p | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pmic_lbat_service.ko` | `pmic_lbat_service` | `GPL` | 59832 | 44 | 15 | — | mediatek,mt6357-lbat_service, mediatek,mt6358-lbat_service | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pmic_lvsys_notify.ko` | `pmic_lvsys_notify` | `GPL` | 24200 | 21 | 2 | — | mediatek,mt6363-lvsys-notify | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `regulator-vibrator.ko` | `regulator_vibrator` | `GPL` | 22936 | 18 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `rtc-mt6397.ko` | `rtc_mt6397` | `GPL v2` | 50312 | 62 | 4 | — | mediatek,mt6323-rtc, mediatek,mt6357-rtc | compat match (mediatek,mt6323-rtc in drivers/rtc/rtc-mt6397.c) |
| `sc8989x_charger.ko` | `sc8989x_charger` | `GPL v2` | 100080 | 63 | 2 | charger_class, mm8013, tcpc_class, musb_hdrc | southchip,sc89890h, southchip,sc89890w | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sgm415xx_charger.ko` | `sgm415xx_charger` | `GPL v2` | 68056 | 50 | 2 | charger_class, tcpc_class, musb_hdrc, mm8013 | sgm,sgm41541, sgm,sgm41542 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Security / TEE / Hypervisor (2)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `isee.ko` | `isee` | `GPL v2` | 287824 | 127 | 197 | bootprof | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `teeperf.ko` | `teeperf` | `GPL v2` | 22744 | 29 | 4 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### USB (14)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `extcon-mtk-usb.ko` | `extcon_mtk_usb` | `GPL` | 37488 | 56 | 0 | tcpc_class | mediatek,extcon-usb | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_usbnet.ko` | `hq_usbnet` | `GPL` | 81016 | 95 | 37 | hq_mii | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pd_adapter.ko` | `mtk_pd_adapter` | `GPL` | 32464 | 37 | 2 | tcpc_class, adapter_class | mediatek,pd_adapter | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pd_charging.ko` | `mtk_pd_charging` | `GPL` | 69392 | 41 | 36 | mtk_charger_algorithm_class, charger_class, adapter_class, mtk_charger_framework | mediatek,charger,pd | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `musb_hdrc.ko` | `musb_hdrc` | `GPL v2` | 661712 | 213 | 194 | phy-generic, aee_aed | mediatek,mt6789-usb20, mediatek,mt6855-usb20 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `musb_main.ko` | `musb_main` | `GPL` | 13888 | 12 | 1 | musb_hdrc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pd_dbg_info.ko` | `pd_dbg_info` | `GPL` | 20224 | 20 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `phy-generic.ko` | `phy_generic` | `GPL` | 24920 | 33 | 5 | — | usb-nop-xceiv | source candidate (drivers/usb/phy/phy-generic.h) |
| `rt_pd_manager.ko` | `rt_pd_manager` | `GPL` | 33232 | 42 | 0 | tcpc_class | mediatek,rt-pd-manager | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `smsc95xx.ko` | `smsc95xx` | `GPL` | 73576 | 90 | 5 | hq_usbnet, hq_kallsyms | — | source candidate (drivers/net/usb/smsc95xx.c) |
| `tcpc_class.ko` | `tcpc_class` | `GPL` | 548120 | 105 | 633 | pd_dbg_info | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `tcpc_cps8851.ko` | `tcpc_cps8851` | `GPL` | 70072 | 68 | 2 | tcpc_class, mm8013 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `tcpci_late_sync.ko` | `tcpci_late_sync` | `GPL` | 11016 | 5 | 0 | tcpc_class | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `usb_meta.ko` | `usb_meta` | `GPL` | 66664 | 72 | 4 | bootprof | mediatek,usb-meta | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Wireless (2)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `clk-fmeter-mt6768.ko` | `clk_fmeter_mt6768` | `GPL` | 28384 | 18 | 1 | clk-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-icc-core.ko` | `mtk_icc_core` | `GPL v2` | 53864 | 50 | 17 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

## 3. `vendor_dlkm` Stage-2 Modules (173 Modules)

### Audio (8)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `mt6768-mt6358.ko` | `mt6768_mt6358` | `GPL v2` | 44960 | 31 | 0 | mtk-sp-spk-amp, snd-soc-mt6768-afe, snd-soc-mt6358, mt6358-accdet | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-afe-external.ko` | `mtk_afe_external` | `GPL v2` | 21456 | 7 | 18 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-btcvsd.ko` | `mtk_btcvsd` | `GPL v2` | 46928 | 50 | 0 | — | mediatek,mtk-btcvsd-snd | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `snd-soc-aw883xx.ko` | `snd_soc_aw883xx` | `GPL v2` | 332544 | 76 | 59 | mtk-sp-spk-amp | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `snd-soc-mt6358.ko` | `snd_soc_mt6358` | `GPL v2` | 252976 | 56 | 5 | mt6358-accdet | mediatek,mt6358-sound, mediatek,mt6366-sound | compat match (mediatek,mt6358-sound in drivers/mfd/mt6397-core.c) |
| `snd-soc-mt6660.ko` | `snd_soc_mt6660` | `GPL` | 34912 | 30 | 2 | mtk-sp-spk-amp | mediatek,mt6660 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `snd-soc-mt6768-afe.ko` | `snd_soc_mt6768_afe` | `GPL v2` | 374216 | 108 | 43 | snd-soc-mtk-common, MTK_INTERNAL_SPM, clk-mt6768, aee_aed | mediatek,mt6768-sound | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `snd-soc-mtk-common.ko` | `snd_soc_mtk_common` | `GPL v2` | 98264 | 64 | 69 | aee_aed, mtk-afe-external | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Camera and media (14)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `cam_qos_4.ko` | `cam_qos_4` | `GPL` | 41320 | 22 | 13 | mtk-icc-core | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `camera_dpe_isp40.ko` | `camera_dpe_isp40` | `GPL` | 120776 | 90 | 14 | mtk-cmdq-drv-ext | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `camera_eeprom_isp4_t.ko` | `camera_eeprom_isp4_t` | `GPL` | 36976 | 33 | 16 | imgsensor_isp4_t | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `camera_fdvt_isp40.ko` | `camera_fdvt_isp40` | `GPL` | 50624 | 70 | 8 | mtk-cmdq-drv-ext | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `camera_isp_4_t.ko` | `camera_isp_4_t` | `GPL` | 323728 | 106 | 24 | cmdq_helper_inf, cam_qos_4, mtk-smi-dbg, ccu_isp4, archcounter_timesync | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `camera_mem.ko` | `camera_mem` | `GPL` | 46112 | 51 | 0 | mtk_sec_heap | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ccu_isp4.ko` | `ccu_isp4` | `GPL` | 99768 | 106 | 51 | mtk-icc-core | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `lenovohyperSched.ko` | `lenovohyperSched` | `GPL` | 107112 | 99 | 56 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-composite.ko` | `mtk_composite` | `GPL` | 21424 | 25 | 0 | — | mediatek,mtk_composite_v4l2_1 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-vcodec-dec-v1.ko` | `mtk_vcodec_dec_v1` | `GPL v2` | 409344 | 225 | 112 | mtk-vcodec-common, mtk-icc-core, iommu_gz, system_heap, mtk_sec_heap, mtk-smi-dbg, iommu_debug | mediatek,mt8173-vcodec-dec, mediatek,mt2712-vcodec-dec | compat match (mediatek,mt8173-vcodec-dec in drivers/media/platform/mediatek/vcodec/decoder/mtk_vcodec_dec.c) |
| `mtk-vcodec-enc-v1.ko` | `mtk_vcodec_enc_v1` | `GPL v2` | 374960 | 201 | 105 | mtk-icc-core, mtk-vcodec-common, mtk-smi-dbg, iommu_gz, mtk_sec_heap, system_heap, mtk-smi, iommu_debug | mediatek,mt8173-vcodec-enc, mediatek,mt2712-vcodec-enc | compat match (mediatek,mt8173-vcodec-enc in drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c) |
| `mtk-vcu.ko` | `mtk_vcu` | `GPL v2` | 155776 | 126 | 37 | aee_aed, mtk-vcodec-common, mtk-cmdq-drv-ext, iommu_gz, cmdq-sec-drv, mtk_sec_heap | mediatek,mt8173-vcu, mediatek,mt2701-vpu | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_jpeg.ko` | `mtk_jpeg` | `GPL v2` | 94256 | 131 | 16 | mtk-icc-core | mediatek,mt8173-jpgdec, mediatek,mt2701-jpgdec | compat match (mediatek,mt8173-jpgdec in drivers/media/platform/mediatek/jpeg/mtk_jpeg_core.c) |
| `v4l2-flash-led-class.ko` | `v4l2_flash_led_class` | `GPL v2` | 24056 | 34 | 3 | — | — | source candidate (drivers/media/v4l2-core/v4l2-flash-led-class.c) |

### Display and graphics (16)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `cmdq-bdg-mailbox.ko` | `cmdq_bdg_mailbox` | `GPL v2` | 43200 | 33 | 9 | spi_slave, mmprofile | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cmdq-bdg-test.ko` | `cmdq_bdg_test` | `GPL v2` | 26768 | 37 | 0 | mtk-cmdq-drv-ext, cmdq-bdg-mailbox | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cmdq-sec-drv.ko` | `cmdq_sec_drv` | `GPL v2` | 107736 | 111 | 39 | gz_tz_system, mtk-cmdq-drv-ext, mmprofile | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cmdq-test.ko` | `cmdq_test` | `GPL v2` | 79568 | 119 | 3 | mtk-cmdq-drv-ext, cmdq-sec-drv | mediatek,cmdq-test | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ged.ko` | `ged` | `GPL` | 1014696 | 227 | 564 | mtk_gpufreq_wrapper_legacy, mtk_gpu_hal, system_heap, mtk_gpu_qos, mediatek-drm, sspm_v1 | mediatek,ged | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gt1151.ko` | `gt1151` | `GPL` | 219256 | 118 | 171 | mtk_disp_notify, tui-common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mali_kbase_mt6768_r49.ko` | `mali_kbase_mt6768_r49` | `GPL` | 1492912 | 401 | 885 | mtk_gpufreq_wrapper_legacy, ged, mtk_gpu_hal, mrdump, emicen | arm,mali-valhall | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mali_mgm_mt6768_r49.ko` | `mali_mgm_mt6768_r49` | `GPL` | 56984 | 41 | 4 | emicen, system_heap | arm,physical-memory-group-manager | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mali_prot_alloc_mt6768_r49.ko` | `mali_prot_alloc_mt6768_r49` | `GPL` | 24376 | 19 | 0 | — | arm,protected-memory-allocator | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mdp_drv_mt6768.ko` | `mdp_drv_mt6768` | `GPL` | 715480 | 228 | 527 | cmdq_helper_inf, iommu_debug, mtk-icc-core, mtk-cmdq-drv-ext, mtk_sec_heap, system_heap, mmprofile, cmdq-sec-drv, aee_aed, mtk-smi-dbg | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_backlight_api.ko` | `met_backlight_api` | `GPL` | 11776 | 8 | 0 | met, leds-mtk, mtk_printk_ctrl | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_disp_sec.ko` | `mtk_disp_sec` | `GPL v2` | 53152 | 38 | 8 | mtk-cmdq-drv-ext, cmdq-sec-drv, mme, mediatek-drm, mtk_sec_heap | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_gpufreq_mt6768.ko` | `mtk_gpufreq_mt6768` | `GPL` | 100256 | 51 | 33 | mtk_gpufreq_wrapper_legacy, clk-common, mrdump, mtk_gpu_hal | mediatek,gpufreq | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_gpufreq_wrapper_legacy.ko` | `mtk_gpufreq_wrapper_legacy` | `GPL` | 104128 | 39 | 57 | mtk_gpu_hal, mtk_pbm, mtk_low_battery_throttling, mtk_battery_oc_throttling | mediatek,gpufreq_wrapper | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_mdpm_v1.ko` | `mtk_mdpm_v1` | `GPL` | 31192 | 18 | 12 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `widevine_driver.ko` | `widevine_driver` | `GPL` | 25728 | 25 | 3 | mtk_sec_heap | mediatek,drm_wv, mediatek,drm-wv | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Input (4)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `mt6358-accdet.ko` | `mt6358_accdet` | `GPL v2` | 86160 | 69 | 15 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_ioctl_touch_boost.ko` | `mtk_ioctl_touch_boost` | `GPL` | 16032 | 12 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nvt_36523n.ko` | `nvt_36523n` | `GPL` | 466736 | 111 | 65 | hqsysfs, mtk_disp_notify, i2c-hid | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `touch_boost.ko` | `touch_boost` | `GPL` | 61976 | 72 | 8 | mtk_ioctl_touch_boost | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### MediaTek platform (18)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `cpuqos_ext.ko` | `cpuqos_ext` | `Proprietary` | 10104 | 1 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `flashlights-aw3641e.ko` | `flashlights_aw3641e` | `GPL` | 31824 | 23 | 5 | mtk-pwm, flashlight | awinic,aw3641e | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_irq_mod.ko` | `gz_irq_mod` | `GPL` | 28840 | 41 | 2 | gz_trusty_mod | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `iommu_gz.ko` | `iommu_gz` | `GPL v2` | 32808 | 27 | 21 | gz_tz_system | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met.ko` | `met` | `GPL` | 1136240 | 153 | 538 | sspm_v1 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_emi_api.ko` | `met_emi_api` | `GPL` | 12464 | 11 | 0 | met, mtk_dramc, mtk-dvfsrc-helper | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_gpu_adv_api.ko` | `met_gpu_adv_api` | `GPL` | 12184 | 10 | 0 | met, mtk_gpu_hal | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_gpu_api.ko` | `met_gpu_api` | `GPL` | 14336 | 20 | 0 | met, mtk_gpu_hal | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_ipi_api.ko` | `met_ipi_api` | `GPL` | 10040 | 1 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_mcupm_api.ko` | `met_mcupm_api` | `GPL` | 10040 | 1 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_scmi_api.ko` | `met_scmi_api` | `GPL` | 11712 | 9 | 0 | met | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_vcore_api.ko` | `met_vcore_api` | `GPL` | 13520 | 16 | 0 | met, mtk-dvfsrc-helper | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-mbox.ko` | `mtk_mbox` | `GPL v2` | 58928 | 38 | 28 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_gpu_qos.ko` | `mtk_gpu_qos` | `GPL` | 33464 | 36 | 6 | mtk_gpu_hal, mtk_gpufreq_wrapper_legacy, mtk_qos_legacy | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_irtx_pwm.ko` | `mtk_irtx_pwm` | `GPL` | 18056 | 22 | 0 | mtk-pwm | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_qos_legacy.ko` | `mtk_qos_legacy` | `GPL v2` | 42784 | 36 | 33 | sspm_v1, mtk_dramc, emicen | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `step_counter.ko` | `step_counter` | `GPL` | 44328 | 31 | 22 | hwmon | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `syscon-reboot-mode.ko` | `syscon_reboot_mode` | `GPL v2` | 14672 | 9 | 0 | reboot-mode | syscon-reboot-mode | source candidate (drivers/power/reset/syscon-reboot-mode.c) |

### Other (54)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `CPU_DVFS.ko` | `CPU_DVFS` | `GPL` | 161720 | 83 | 134 | mtk_ppm_v3, sspm_v1, aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `archcounter_timesync.ko` | `archcounter_timesync` | `GPL` | 16792 | 6 | 4 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `arm_dsu_pmu.ko` | `arm_dsu_pmu` | `GPL v2` | 33528 | 35 | 0 | — | arm,dsu-pmu | compat match (arm,dsu-pmu in drivers/perf/arm_dsu_pmu.c) |
| `atf_logger.ko` | `atf_logger` | `GPL` | 44136 | 37 | 2 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cfg80211.ko` | `cfg80211` | `GPL` | 2073616 | 196 | 297 | rfkill | regulatory.db.p7s, regulatory.db | source candidate (drivers/staging/wlan-ng/cfg80211.c) |
| `extend_reclaim.ko` | `extend_reclaim` | `GPL` | 16744 | 14 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `fhctl.ko` | `fhctl` | `GPL v2` | 120464 | 44 | 5 | clk-common, aee_aed, sspm_v1 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `flashlight.ko` | `flashlight` | `GPL` | 86736 | 43 | 21 | mtk_pbm, mtk_low_battery_throttling, mtk_bp_thl, mtk_battery_oc_throttling | mediatek,flashlight_core | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `fpsgo.ko` | `fpsgo` | `Proprietary` | 68448 | 47 | 17 | mtk_fpsgo | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `fusion.ko` | `fusion` | `GPL` | 42552 | 21 | 29 | hwmon | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gamerotvechub.ko` | `gamerotvechub` | `GPL` | 15120 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gmagrotvechub.ko` | `gmagrotvechub` | `GPL` | 15128 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gravityhub.ko` | `gravityhub` | `GPL` | 15016 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hall_mod.ko` | `hall_mod` | `GPL v2` | 17224 | 23 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `himax_mmi.ko` | `himax_mmi` | `GPL` | 748976 | 119 | 336 | hqsysfs, i2c-hid, mtk_disp_notify | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_mii.ko` | `hq_mii` | `GPL` | 20312 | 7 | 10 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hq_smsc.ko` | `hq_smsc` | `GPL` | 30888 | 25 | 7 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hqsysfs.ko` | `hqsysfs` | `GPL` | 39168 | 23 | 7 | mm8013, hqsys_pcba | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `linearacchub.ko` | `linearacchub` | `GPL` | 15048 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `load_track.ko` | `load_track` | `GPL` | 21056 | 20 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mac80211.ko` | `mac80211` | `GPL` | 1993896 | 319 | 516 | cfg80211, libarc4 | — | source candidate (drivers/net/wireless/mediatek/mt76/mac80211.c) |
| `main2af.ko` | `main2af` | `GPL` | 139208 | 46 | 66 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `main3af.ko` | `main3af` | `GPL` | 50280 | 42 | 10 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mainaf.ko` | `mainaf` | `GPL` | 374552 | 49 | 317 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mcdi.ko` | `mcdi` | `GPL v2` | 148808 | 67 | 93 | MTK_INTERNAL_SPM, mtk_cpuidle, sspm_v1 | — | source candidate (drivers/cdx/controller/mcdi.h) |
| `mtk-cqdma.ko` | `mtk_cqdma` | `GPL v2` | 36440 | 66 | 0 | — | mediatek,cqdma, mediatek,mt6853-cqdma | source candidate (drivers/dma/mediatek/mtk-cqdma.c) |
| `mtk-pwm.ko` | `mtk_pwm` | `GPL` | 78968 | 27 | 75 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-sp-spk-amp.ko` | `mtk_sp_spk_amp` | `GPL v2` | 23744 | 9 | 9 | — | mediatek,speaker_amp | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-vcodec-common.ko` | `mtk_vcodec_common` | `GPL v2` | 118664 | 78 | 74 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_cm_mgr.ko` | `mtk_cm_mgr` | `GPL` | 72864 | 36 | 60 | sspm_v1, mtk_disp_notify | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_cm_mgr_mt6768.ko` | `mtk_cm_mgr_mt6768` | `GPL` | 36040 | 61 | 7 | mtk_cm_mgr, mtk_dramc, mtk-dvfsrc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_fpsgo.ko` | `mtk_fpsgo` | `GPL` | 1003552 | 177 | 472 | cpufreq_sugov_ext, mtk_perf_ioctl, mediatek-drm, scheduler, powerhal_cpu_ctrl, mtk_cm_mgr, mtk-dvfsrc, ged | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_gpu_hal.ko` | `mtk_gpu_hal` | `GPL` | 58968 | 10 | 85 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_perf_common.ko` | `mtk_perf_common` | `GPL` | 110408 | 84 | 48 | mtk_qos_legacy, mtk-dvfsrc-helper, CPU_DVFS, cpufreq_sugov_ext, blocktag, mtk_gpu_hal | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_perf_ioctl.ko` | `mtk_perf_ioctl` | `GPL` | 33088 | 16 | 25 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_rpmsg_mbox.ko` | `mtk_rpmsg_mbox` | `GPL v2` | 16336 | 14 | 3 | mtk-mbox | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_sec_heap.ko` | `mtk_sec_heap` | `GPL v2` | 74440 | 70 | 10 | iommu_gz, trusted_mem, system_heap | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_tinysys_ipi.ko` | `mtk_tinysys_ipi` | `GPL v2` | 30736 | 28 | 10 | mtk_rpmsg_mbox, mtk-mbox | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `orienthub.ko` | `orienthub` | `GPL` | 15136 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `reboot-mode.ko` | `reboot_mode` | `GPL v2` | 16864 | 16 | 4 | — | — | source candidate (drivers/power/reset/reboot-mode.c) |
| `rotatvechub.ko` | `rotatvechub` | `GPL` | 15104 | 13 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `rps_perf.ko` | `rps_perf` | `GPL` | 11920 | 11 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sample_module.ko` | `sample_module` | `GPL` | 10728 | 2 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `scheduler.ko` | `scheduler` | `GPL` | 639160 | 241 | 273 | cpufreq_sugov_ext, powerhal_cpu_ctrl | — | source candidate (drivers/gpu/drm/i915/gvt/scheduler.c) |
| `sec.ko` | `sec` | `GPL v2` | 48520 | 41 | 53 | — | — | source candidate (drivers/crypto/hisilicon/sec2/sec.h) |
| `situationhub.ko` | `situationhub` | `GPL` | 43872 | 33 | 16 | situation, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `stepsignhub.ko` | `stepsignhub` | `GPL` | 21920 | 20 | 0 | step_counter, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sub2af.ko` | `sub2af` | `GPL` | 36936 | 41 | 1 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `subaf.ko` | `subaf` | `GPL` | 63152 | 43 | 33 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `t-base-tui.ko` | `t_base_tui` | `GPL v2` | 50536 | 50 | 32 | mcDrvModule-ffa, mtk_sec_heap, trusted_mem, tui-common, mediatek-drm | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `trace_mmstat.ko` | `trace_mmstat` | `GPL` | 45672 | 54 | 5 | mtk_gpu_hal | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `tui-common.ko` | `tui_common` | `GPL` | 14232 | 2 | 3 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `uload_ind.ko` | `uload_ind` | `GPL` | 46344 | 38 | 3 | load_track | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `uncali_acchub.ko` | `uncali_acchub` | `GPL` | 14736 | 12 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Power and sensors (38)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `MTK_INTERNAL_SPM.ko` | `MTK_INTERNAL_SPM` | `GPL` | 374824 | 113 | 235 | mrdump, mtk_dramc, aee_aed, mtk_power_gs_v1, mtk_cpuidle, sspm_v1, pinctrl-mtk-common-v2_debug, clk-mt6768, clk-mt6768-pg, mtk_mdpm_v1, musb_hdrc, thermal_monitor | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `Upower.ko` | `Upower` | `GPL` | 68632 | 22 | 66 | mediatek_static_power, sspm_v1 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `accel_common.ko` | `accel_common` | `GPL` | 44688 | 43 | 19 | hwmon | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `accelhub.ko` | `accelhub` | `GPL` | 36912 | 43 | 1 | sensorHub, accel_common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `alsps_common.ko` | `alsps_common` | `GPL` | 66328 | 42 | 41 | hwmon | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `alspshub.ko` | `alspshub` | `GPL` | 49072 | 51 | 4 | sensorHub, alsps_common | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cpufreq_sugov_ext.ko` | `cpufreq_sugov_ext` | `GPL` | 334400 | 124 | 250 | Upower | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gyro_common.ko` | `gyro_common` | `GPL` | 47952 | 43 | 24 | hwmon | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gyrohub.ko` | `gyrohub` | `GPL` | 39056 | 47 | 1 | gyro_common, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `hwmon.ko` | `hwmon` | `GPL` | 51920 | 35 | 32 | — | — | source candidate (drivers/hwmon/hwmon.c) |
| `imgsensor_isp4_t.ko` | `imgsensor_isp4_t` | `GPL v2` | 533696 | 97 | 116 | mm8013, clk-common, aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `leds-mt6370-flash.ko` | `leds_mt6370_flash` | `GPL v2` | 30880 | 40 | 0 | flashlight, v4l2-flash-led-class | mediatek,mt6370-flashlight | compat match (mediatek,mt6370-flashlight in drivers/mfd/mt6370.c) |
| `mediatek_eem.ko` | `mediatek_eem` | `GPL` | 154752 | 77 | 201 | aee_aed, thermal_monitor, mtk_gpufreq_mt6768, CPU_DVFS, mtk_ppm_v3, mcdi, Upower | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mediatek_static_power.ko` | `mediatek_static_power` | `GPL` | 58376 | 20 | 20 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `met_sspm_api.ko` | `met_sspm_api` | `GPL` | 13032 | 15 | 0 | met, sspm_v1 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mt63xx-debug.ko` | `mt63xx_debug` | `GPL` | 16776 | 16 | 0 | — | mediatek,mt63xx-debug | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-dvfsrc-devfreq.ko` | `mtk_dvfsrc_devfreq` | `GPL v2` | 15872 | 16 | 0 | mtk-dvfsrc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-dvfsrc-helper.ko` | `mtk_dvfsrc_helper` | `GPL v2` | 152992 | 70 | 53 | mtk-dvfsrc, mtk-mmdvfs-debug, mtk_dramc, aee_aed, sspm_v1 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk-dvfsrc-start.ko` | `mtk_dvfsrc_start` | `GPL v2` | 14208 | 11 | 0 | mtk-dvfsrc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_battery_oc_throttling.ko` | `mtk_battery_oc_throttling` | `GPL` | 43296 | 38 | 11 | — | mediatek,mt6357-battery_oc_throttling, mediatek,mt6358-battery_oc_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_bp_thl.ko` | `mtk_bp_thl` | `GPL` | 38104 | 29 | 6 | — | mediatek,mtk-bp-thl | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_cpu_power_throttling.ko` | `mtk_cpu_power_throttling` | `GPL` | 44512 | 39 | 1 | mtk_low_battery_throttling, mtk_battery_oc_throttling, mtk_bp_thl | mediatek,cpu-power-throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_dynamic_loading_throttling.ko` | `mtk_dynamic_loading_throttling` | `GPL` | 34000 | 40 | 6 | — | mediatek,mt6357-dynamic_loading_throttling, mediatek,mt6358-dynamic_loading_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_ioctl_powerhal.ko` | `mtk_ioctl_powerhal` | `GPL` | 22504 | 15 | 10 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_low_battery_throttling.ko` | `mtk_low_battery_throttling` | `GPL` | 83072 | 60 | 8 | pmic_lbat_service, pmic_lvsys_notify | mediatek,low_battery_throttling | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_pbm.ko` | `mtk_pbm` | `GPL` | 51136 | 55 | 12 | mtk_dynamic_loading_throttling, mtk_mdpm_v1 | mediatek,pbm | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_power_gs_v1.ko` | `mtk_power_gs_v1` | `GPL` | 52416 | 29 | 61 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_ppm_v3.ko` | `mtk_ppm_v3` | `GPL` | 289632 | 85 | 98 | mtk_pbm, mtk_battery_oc_throttling, mtk_low_battery_throttling, mtk_disp_notify, mtk_cpuhp, Upower | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nvmem-mt635x-efuse.ko` | `nvmem_mt635x_efuse` | `GPL v2` | 22880 | 29 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `powerhal_cpu_ctrl.ko` | `powerhal_cpu_ctrl` | `GPL` | 59752 | 61 | 24 | mtk_ioctl_powerhal | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `scp.ko` | `scp` | `GPL` | 200248 | 132 | 141 | MTK_INTERNAL_SPM, mtk-dvfsrc-helper, emimpu, aee_aed | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sensorHub.ko` | `sensorHub` | `GPL` | 114744 | 100 | 57 | scp | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sensor_list.ko` | `sensor_list` | `GPL` | 18112 | 20 | 1 | sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sensor_probe.ko` | `sensor_probe` | `GPL` | 12824 | 14 | 0 | accel_common, gyro_common, alsps_common, step_counter, situation, fusion | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `situation.ko` | `situation` | `GPL` | 35016 | 27 | 18 | hwmon, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `sspm_v1.ko` | `sspm_v1` | `GPL v2` | 87392 | 74 | 62 | emimpu | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `thermal_monitor.ko` | `thermal_monitor` | `GPL` | 1137168 | 176 | 284 | aee_aed, mtk_gpufreq_wrapper_legacy, mtk_gpu_hal, mtk_ppm_v3, leds-mtk, connadp, mtk_gpufreq_mt6768, mtk_disp_notify | mediatek,mtk_ts_pmic, mediatek,mt6358_ts_buck1 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `uncali_gyrohub.ko` | `uncali_gyrohub` | `GPL` | 16240 | 14 | 0 | fusion, sensorHub | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### Security / TEE / Hypervisor (7)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `gz_ipc_mod.ko` | `gz_ipc_mod` | `GPL v2` | 77032 | 83 | 17 | gz_trusty_mod | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_log_mod.ko` | `gz_log_mod` | `GPL` | 29752 | 39 | 1 | gz_trusty_mod | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_main_mod.ko` | `gz_main_mod` | `GPL v2` | 86296 | 66 | 24 | gz_tz_system, gz_trusty_mod, gz_ipc_mod, mtk_sec_heap, trusted_mem | mediatek,trusty-mtee-v1 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_trusty_mod.ko` | `gz_trusty_mod` | `GPL` | 50296 | 57 | 18 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_tz_system.ko` | `gz_tz_system` | `GPL v2` | 74592 | 40 | 57 | gz_ipc_mod, gz_trusty_mod | mediatek,trusty-tz | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gz_virtio_mod.ko` | `gz_virtio_mod` | `GPL v2` | 41504 | 57 | 2 | gz_trusty_mod | android,trusty-virtio-v1, android,nebula-virtio-v1 | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `trusted_mem.ko` | `trusted_mem` | `GPL v2` | 139728 | 72 | 114 | gz_tz_system, iommu_gz, mcDrvModule-ffa | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

### USB (5)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `hq_usbnet.ko` | `hq_usbnet` | `GPL` | 81016 | 95 | 37 | hq_mii | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_u_ether.ko` | `mtk_u_ether` | `GPL v2` | 67536 | 63 | 30 | rps_perf | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mtk_usb_f_rndis.ko` | `mtk_usb_f_rndis` | `GPL` | 66040 | 75 | 18 | mtk_u_ether | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `musb_boost.ko` | `musb_boost` | `GPL v2` | 62232 | 45 | 17 | musb_hdrc, mtk-dvfsrc, mtk-dvfsrc-helper | mediatek,usb-boost | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `smsc95xx.ko` | `smsc95xx` | `GPL` | 73576 | 90 | 5 | hq_usbnet, hq_kallsyms | — | source candidate (drivers/net/usb/smsc95xx.c) |

### Wireless (9)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `bt_drv_connac1x.ko` | `bt_drv_connac1x` | `Dual BSD/GPL` | 101096 | 99 | 33 | wmt_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `btif_drv.ko` | `btif_drv` | `GPL` | 215128 | 86 | 119 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `conn_md_drv.ko` | `conn_md_drv` | `GPL` | 52624 | 37 | 22 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `connadp.ko` | `connadp` | `GPL` | 92480 | 56 | 73 | mtk_low_battery_throttling | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `fmradio_drv_mt6631.ko` | `fmradio_drv_mt6631` | `GPL` | 448176 | 98 | 231 | wmt_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `gps_drv_stp.ko` | `gps_drv_stp` | `GPL` | 117568 | 77 | 69 | wmt_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `wlan_drv_gen4m_6768.ko` | `wlan_drv_gen4m_6768` | `Dual BSD/GPL` | 5702216 | 355 | 4493 | emimpu, aee_aed, wmt_chrdev_wifi, cfg80211, connadp, mtk_disp_notify, pmic_lbat_service, wmt_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `wmt_chrdev_wifi.ko` | `wmt_chrdev_wifi` | `Dual BSD/GPL` | 55160 | 33 | 15 | wmt_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `wmt_drv.ko` | `wmt_drv` | `GPL` | 1800992 | 251 | 981 | connadp, emimpu, aee_aed, mtk_disp_notify, conn_md_drv, btif_drv | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

## 4. `system_dlkm` Signed GKI Modules (78 Modules)

### GKI Core / Virtualization / Networking (78)

| File | Module | License | Size (B) | Imports | Exports | Depends | DT Compatibles / Firmware | Upstream Check |
|---|---|---|---:|---:|---:|---|---|---|
| `6lowpan.ko` | `6lowpan` | `GPL` | 43897 | 29 | 13 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `8021q.ko` | `8021q` | `GPL` | 72969 | 96 | 20 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `9pnet.ko` | `9pnet` | `GPL` | 169089 | 84 | 63 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `9pnet_fd.ko` | `9pnet_fd` | `GPL` | 39057 | 43 | 0 | 9pnet | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `aqc111.ko` | `aqc111` | `GPL` | 48297 | 52 | 0 | usbnet | — | source candidate (drivers/net/usb/aqc111.h) |
| `asix.ko` | `asix` | `GPL` | 99905 | 99 | 29 | usbnet, mii | — | source candidate (drivers/net/usb/asix.h) |
| `ax88179_178a.ko` | `ax88179_178a` | `GPL` | 73273 | 58 | 0 | usbnet, mii | — | source candidate (drivers/net/usb/ax88179_178a.c) |
| `bluetooth.ko` | `bluetooth` | `GPL` | 1266377 | 232 | 422 | rfkill | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `bsd_comp.ko` | `bsd_comp` | `Dual BSD/GPL` | 21417 | 9 | 0 | ppp_generic | — | source candidate (drivers/net/ppp/bsd_comp.c) |
| `btbcm.ko` | `btbcm` | `GPL` | 46281 | 23 | 9 | bluetooth | — | source candidate (drivers/bluetooth/btbcm.h) |
| `btqca.ko` | `btqca` | `GPL` | 46425 | 30 | 5 | bluetooth | — | source candidate (drivers/bluetooth/btqca.h) |
| `btsdio.ko` | `btsdio` | `GPL` | 31745 | 33 | 0 | bluetooth | — | source candidate (drivers/bluetooth/btsdio.c) |
| `can-bcm.ko` | `can_bcm` | `Dual BSD/GPL` | 52561 | 76 | 0 | can | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `can-dev.ko` | `can_dev` | `GPL v2` | 80657 | 63 | 49 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `can-gw.ko` | `can_gw` | `Dual BSD/GPL` | 43609 | 43 | 0 | can | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `can-raw.ko` | `can_raw` | `Dual BSD/GPL` | 44041 | 59 | 0 | can | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `can.ko` | `can` | `Dual BSD/GPL` | 50081 | 57 | 9 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `cctrng.ko` | `cctrng` | `GPL v2` | 27673 | 41 | 0 | — | arm,cryptocell-713-trng, arm,cryptocell-703-trng | compat match (arm,cryptocell-713-trng in drivers/char/hw_random/cctrng.c) |
| `cdc-acm.ko` | `cdc_acm` | `GPL` | 77425 | 95 | 0 | — | — | source candidate (drivers/usb/class/cdc-acm.c) |
| `cdc_eem.ko` | `cdc_eem` | `GPL` | 20137 | 24 | 0 | usbnet | — | source candidate (drivers/net/usb/cdc_eem.c) |
| `cdc_ether.ko` | `cdc_ether` | `GPL` | 34369 | 30 | 7 | usbnet | — | source candidate (drivers/net/usb/cdc_ether.c) |
| `cdc_ncm.ko` | `cdc_ncm` | `Dual BSD/GPL` | 59329 | 71 | 11 | usbnet, cdc_ether | — | source candidate (drivers/net/usb/cdc_ncm.c) |
| `diag.ko` | `diag` | `Dual BSD/GPL` | 14777 | 11 | 0 | tipc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ftdi_sio.ko` | `ftdi_sio` | `GPL` | 160641 | 48 | 0 | usbserial | — | source candidate (drivers/usb/serial/ftdi_sio.c) |
| `gzvm.ko` | `gzvm` | `GPL` | 110017 | 118 | 57 | — | mediatek,geniezone | compat match (mediatek,geniezone in drivers/virt/geniezone/gzvm_main.c) |
| `hci_uart.ko` | `hci_uart` | `GPL` | 181937 | 176 | 21 | bluetooth, btbcm, btqca | ti,cc2560, ti,wl1271-st | compat match (ti,cc2560 in drivers/bluetooth/hci_ll.c) |
| `hidp.ko` | `hidp` | `GPL` | 78433 | 105 | 6 | bluetooth | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ieee802154.ko` | `ieee802154` | `GPL v2` | 266289 | 93 | 63 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ieee802154_6lowpan.ko` | `ieee802154_6lowpan` | `GPL` | 47265 | 64 | 9 | 6lowpan, ieee802154 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `ieee802154_socket.ko` | `ieee802154_socket` | `GPL` | 51481 | 76 | 0 | ieee802154 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `kheaders.ko` | `kheaders` | `GPL v2` | 4193833 | 5 | 2 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `l2tp_core.ko` | `l2tp_core` | `GPL` | 111377 | 81 | 21 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `l2tp_ppp.ko` | `l2tp_ppp` | `GPL` | 56889 | 82 | 0 | pppox, l2tp_core, ppp_generic | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `libarc4.ko` | `libarc4` | `GPL` | 11465 | 1 | 2 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `mac802154.ko` | `mac802154` | `GPL v2` | 260225 | 135 | 71 | ieee802154 | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `macsec.ko` | `macsec` | `GPL v2` | 117505 | 99 | 3 | — | — | source candidate (drivers/net/macsec.c) |
| `mii.ko` | `mii` | `GPL` | 21017 | 7 | 10 | — | — | source candidate (drivers/net/mii.c) |
| `nfc.ko` | `nfc` | `GPL` | 182473 | 129 | 106 | rfkill | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_dest.ko` | `nhc_dest` | `GPL` | 12313 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_fragment.ko` | `nhc_fragment` | `GPL` | 12321 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_hop.ko` | `nhc_hop` | `GPL` | 12313 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_ipv6.ko` | `nhc_ipv6` | `GPL` | 12249 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_mobility.ko` | `nhc_mobility` | `GPL` | 12321 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_routing.ko` | `nhc_routing` | `GPL` | 12257 | 3 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `nhc_udp.ko` | `nhc_udp` | `GPL` | 15601 | 7 | 0 | 6lowpan | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `open-dice.ko` | `open_dice` | `GPL v2` | 18393 | 20 | 0 | — | — | source candidate (drivers/misc/open-dice.c) |
| `ppp_deflate.ko` | `ppp_deflate` | `Dual BSD/GPL` | 22353 | 20 | 0 | ppp_generic | — | source candidate (drivers/net/ppp/ppp_deflate.c) |
| `ppp_generic.ko` | `ppp_generic` | `GPL` | 87761 | 110 | 11 | slhc | — | source candidate (drivers/net/ppp/ppp_generic.c) |
| `ppp_mppe.ko` | `ppp_mppe` | `Dual BSD/GPL` | 24729 | 18 | 0 | ppp_generic, libarc4 | — | source candidate (drivers/net/ppp/ppp_mppe.h) |
| `pppox.ko` | `pppox` | `GPL` | 20065 | 12 | 5 | ppp_generic | — | source candidate (drivers/net/ppp/pppox.c) |
| `pps_core.ko` | `pps_core` | `GPL` | 37161 | 46 | 7 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `pptp.ko` | `pptp` | `GPL` | 34849 | 58 | 0 | pppox, ppp_generic | — | source candidate (drivers/net/ppp/pptp.c) |
| `ptp.ko` | `ptp` | `GPL` | 67633 | 71 | 19 | pps_core | — | source candidate (drivers/net/wireless/intel/iwlwifi/mvm/ptp.c) |
| `ptp_kvm.ko` | `ptp_kvm` | `GPL` | 18793 | 12 | 3 | ptp | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `r8152.ko` | `r8152` | `GPL` | 227569 | 128 | 1 | mii | rtl_nic/rtl8153a-2.fw, rtl_nic/rtl8153a-3.fw | source candidate (drivers/net/usb/r8152.c) |
| `r8153_ecm.ko` | `r8153_ecm` | `GPL` | 18945 | 15 | 0 | cdc_ether, usbnet, r8152 | — | source candidate (drivers/net/usb/r8153_ecm.c) |
| `rfcomm.ko` | `rfcomm` | `GPL` | 143393 | 146 | 18 | bluetooth | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `rfkill.ko` | `rfkill` | `GPL` | 59793 | 58 | 15 | — | — | source candidate (drivers/net/wireless/realtek/rtl818x/rtl8187/rfkill.c) |
| `rtl8150.ko` | `rtl8150` | `GPL` | 38937 | 53 | 0 | — | — | source candidate (drivers/net/usb/rtl8150.c) |
| `slcan.ko` | `slcan` | `GPL` | 38737 | 54 | 3 | can-dev | — | source candidate (drivers/net/can/slcan/slcan.h) |
| `slhc.ko` | `slhc` | `Dual BSD/GPL` | 20849 | 11 | 6 | — | — | source candidate (drivers/net/slip/slhc.c) |
| `tipc.ko` | `tipc` | `Dual BSD/GPL` | 691537 | 251 | 312 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `tls.ko` | `tls` | `Dual BSD/GPL` | 154833 | 141 | 46 | — | — | source candidate (drivers/net/ethernet/netronome/nfp/crypto/tls.c) |
| `usbmon.ko` | `usbmon` | `GPL` | 69729 | 64 | 14 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `usbnet.ko` | `usbnet` | `GPL` | 84745 | 95 | 37 | mii | — | source candidate (drivers/net/usb/usbnet.c) |
| `usbserial.ko` | `usbserial` | `GPL v2` | 84825 | 106 | 32 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `vcan.ko` | `vcan` | `Dual BSD/GPL` | 20225 | 16 | 0 | can-dev | — | source candidate (drivers/net/can/vcan.c) |
| `vcpu_stall_detector.ko` | `vcpu_stall_detector` | `GPL` | 21409 | 22 | 0 | — | qemu,vcpu-stall-detector | compat match (qemu,vcpu-stall-detector in drivers/misc/vcpu_stall_detector.c) |
| `virtio_balloon.ko` | `virtio_balloon` | `GPL` | 44241 | 79 | 0 | — | — | source candidate (drivers/virtio/virtio_balloon.c) |
| `virtio_blk.ko` | `virtio_blk` | `GPL` | 54761 | 99 | 0 | — | — | source candidate (drivers/block/virtio_blk.c) |
| `virtio_console.ko` | `virtio_console` | `GPL` | 67769 | 102 | 1 | — | — | source candidate (drivers/char/virtio_console.c) |
| `virtio_pci.ko` | `virtio_pci` | `GPL` | 58609 | 92 | 11 | virtio_pci_modern_dev, virtio_pci_legacy_dev | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `virtio_pci_legacy_dev.ko` | `virtio_pci_legacy_dev` | `GPL` | 24361 | 16 | 12 | — | — | source candidate (drivers/virtio/virtio_pci_legacy_dev.c) |
| `virtio_pci_modern_dev.ko` | `virtio_pci_modern_dev` | `GPL` | 34961 | 24 | 19 | — | — | source candidate (drivers/virtio/virtio_pci_modern_dev.c) |
| `vmw_vsock_virtio_transport.ko` | `vmw_vsock_virtio_transport` | `GPL v2` | 41393 | 76 | 0 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `wwan.ko` | `wwan` | `GPL v2` | 53905 | 76 | 8 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `zram.ko` | `zram` | `Dual BSD/GPL` | 85249 | 112 | 10 | zsmalloc | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |
| `zsmalloc.ko` | `zsmalloc` | `Dual BSD/GPL` | 56193 | 51 | 11 | — | — | vendor-specific / not found by name or DT compat in kernel-common/drivers/ |

