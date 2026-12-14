# Live Battery, Charging & Power Management Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `NOT TESTED ON PHYSICAL LINUX`

- **Battery & Charger (`dumpsys battery` + `/sys/class/power_supply/`):**
  - `battery` -> `11004000.i2c/i2c-7/7-0055/power_supply/battery` (`Charge counter: 4,435,200 uAh` at `63%` -> ~`7,040 mAh` nominal, `4221 mV`, `33.7 °C`).
  - `charger` -> `11004000.i2c/i2c-7/7-006a/power_supply/charger` (MediaTek `mt6370_charger.ko`, max `1.5 A` / `12 V` input).
  - Fuel gauge / PMIC: `mt6358_battery.ko`, `mt6358_regulator.ko`, `mt635x_auxadc.ko`, `mt6370_regulator.ko`, `mtk_scpsys_mt6768.ko`, `MTK_INTERNAL_SPM.ko`.
- **Thermal & Suspend:** `/sys/class/thermal/` populated; `dumpsys power` active. Linux `upower`/power-profiles and `systemd` suspend/resume remain `NOT TESTED ON PHYSICAL LINUX`.
