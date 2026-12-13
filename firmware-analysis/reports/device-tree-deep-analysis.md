# TB330FU Device Tree (`DTB`) & `DTBO` Deep Analysis (Stage 8B — Priority 5)

**Status:** `VERIFIED FROM FIRMWARE` (parsed `vendor_boot/dtb.dts` `6,459` lines + `dtbo/overlay_0.dts` `1,914` lines -> [device-tree-nodes.json](../inventory/device-tree-nodes.json), `548` nodes)  
**Sources:** `vendor_boot.img` DTB (`156,611`-byte FDT) + `dtbo.img` (`count=1`, `252,373`-byte overlay)

---

## 1. SoC, CPU Topology & Memory (`vendor_boot/dtb.dts`)

- **Machine Model:** `model = "MT6768"`, `compatible = "mediatek,MT6768"` (`mt8786` clock-buffer compat in DTBO).
- **Big.LITTLE CPU Topology (`8` cores):**
  - `cpu@000`–`cpu@003` + `cpu@100`–`cpu@101` (`6` efficiency cores): `compatible = "arm,cortex-a55"`
  - `cpu@102`–`cpu@103` (`2` performance cores): `compatible = "arm,cortex-a75"`
  - `psci`: `compatible = "arm,psci-1.0"`; `pmu`: `compatible = "arm,armv8-pmuv3"`.
- **Reserved Memory Regions:**
  - `ssmr-reserved-cma_memory` (`shared-dma-pool`)
  - `reserve-memory-sspm_share` (`mediatek,reserve-memory-sspm_share`, `status = "okay"`)
  - `reserve-memory-scp_share` (`mediatek,reserve-memory-scp_share`)
  - `consys-reserve-memory` (`mediatek,consys-reserve-memory`, contiguous memory for MT6631/CONNSYS Wi-Fi/BT)
  - `ion-carveout-heap` (`mediatek,ion-carveout-heap`)
- **`chosen/bootargs`:** `console=tty0 root=/dev/ram vmalloc=400M swiotlb=noforce 8250.nr_uarts=2 cgroup.memory=nosocket,nokmem firmware_class.path=/vendor/firmware loop.max_part=7 log_buf_len=2m initcall_debug=1 transparent_hugepage=never`.

---

## 2. Subsystems Hardware Map (`DTB` + `DTBO`)

### Clocks, Pinctrl, Reset & Power Domains
- `topckgen@10000000` (`mediatek,topckgen`), `infracfg_ao@10001000` (`mediatek,infracfg_ao`), `apmixed@1000c000` (`mediatek,apmixed`), `topckgen_ao@1001b000` (`mediatek,topckgen_ao`)
- `power-controller@10006000` (`mediatek,mt6768-scpsys`), `pinctrl` (`mediatek,mt6768-pinctrl`), `m4u@10205000` (`mediatek,mt6768-m4u`), `toprgu@10007000` (`mediatek,mt6768-wdt`)
- DTBO clock buffers: `mediatek,mt8786-clkbuf`, `mediatek,mt6358-tb-clkbuf`

### Display & Backlight
- MediaTek Display Pipeline: `dispsys_config@14000000` (`mediatek,mt6768-mmsys`), `disp_mutex0@14001000`, `disp_ovl0@1400b000`, `disp_ovl0_2l@1400c000`, `disp_rdma0@1400d000`, `disp_wdma0@1400e000`, `disp_color0@1400f000`, `disp_ccorr0@14010000`, `disp_aal0@14011000`, `disp_gamma0@14012000`, `disp_dither0@14013000`, `disp_rsz0@14015000`, `dsi@14014000` (`mediatek,mt6768-dsi`), `mipi_tx_config@11c80000` (`mediatek,mt6768-mipi-tx`), `disp_pwm0@1100e000`
- DTBO Panel Variants (`fragment@22`):
  - `panel@0`: `hx83102j_dsi_vdo_boe_drv,lcm` (Himax HX83102J BOE)
  - `panel2@1`: `nt36523n_dsi_vdo_boe_drv,lcm` (Novatek NT36523N BOE)
  - `panel3@2`: `nt36523n_dsi_vdo_tcl_drv,lcm` (Novatek NT36523N TCL)
- Backlight / Bias ICs (DTBO): `ktz8866,bias,backlight`, `tps65132,bias`, `mediatek,mt6372-backlight`

### GPU (`Mali-G52 MC2`)
- `mali@13040000`: `compatible = "mediatek,mali", "arm,mali-valhall"`, `reg = <0x00 0x13040000 0x00 0x4000>`
- OPP & DVFS helpers: `opp-table0` (`operating-points-v2`), `gpufreq` (`mediatek,gpufreq`), `gpufreq_wrapper` (`mediatek,gpufreq_wrapper`), `gpu-prefence` (`mediatek,gpu_prefence`)

### Storage (`eMMC` & `microSD`)
- `mmc@11230000` (`mediatek,mt6768-mmc`, `status = "okay"`): Primary internal **64 GB eMMC** (`mmcblk0`)
- `mmc@11240000` (`mediatek,mt6768-mmc`, `status = "okay"`): External **microSD slot** (`mmcblk1` / Android `sdcard1`)
- No UFS controller present.

### Touchscreen, HID & Buttons
- `touch` (`himax,hxcommon`, `novatek,NVT-ts-spi`, SPI bus in `dtbo` `fragment@70`)
- `keyboard@60` (`hid-over-i2c`, `dtbo` `fragment@7` — POGO-pin keyboard / accessory interface)
- `kp@10010000` (`mediatek,kp` — physical volume/matrix keys), `mt6358-accdet` (`status = "okay"` — headset jack detection), `mt6358-keys` (power key)

### Audio
- `mt6768-afe-pcm@11220000` (`mediatek,mt6768-sound`), `sound` (`mediatek,mt6768-mt6358-sound`), `mt6358codec` (`mediatek,mt6358-sound`), `audio_sram@11221000`
- **Quad SmartPA Amplifiers (`dtbo` `fragment@63`):** `aw883xx@34`, `@35`, `@36`, `@37` (`awinic,aw883xx_smartpa`, all `status = "okay"`)

### USB-C & PHY
- `usb0@11200000` (`mediatek,mt6768-usb20`) + `usb-phy@11cc0000` (`mediatek,generic-tphy-v1`, `status = "okay"`): **USB 2.0 OTG / Dual-Role (`musb_hdrc`) ONLY — no USB 3.0 SuperSpeed or DisplayPort Alt-Mode hardware present.**
- Type-C PD / Role Switch: `rt1711_type_c_port0@4e` (`cps,cps8851`, `status = "okay"`), `usb_type_c@4e` (`mediatek,usb_type_c`, `status = "okay"`), `mt6370_typec` (`mediatek,mt6370-tcpc`), `extcon_usb` (`mediatek,extcon-usb`)

### Wireless, Power, PMIC & Coprocessors
- Wireless: `wifi@18000000` (`mediatek,wifi`), `btif@1100c000` (`mediatek,btif`), `mt6660@34` (`mediatek,mt6660`, `status = "okay"`)
- PMIC (`pwrap@1000d000/main_pmic`): `mt6358` regulators, RTC (`mt6358-rtc`), auxadc (`mt6358-auxadc`), thermal sensors (`mt6358_ts_buck1..3`, `mtk_ts_pmic`), eFuse (`mt6358-efuse`), battery/OC throttling
- Coprocessors: `scp@10500000` (`mediatek,scp`, `status = "okay"` — handles sensorhub), `sspm@10440000` (`mediatek,sspm` — CPU DVFS/power)
