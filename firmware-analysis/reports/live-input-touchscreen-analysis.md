# Live Input, Touchscreen & Buttons Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` / `NOT TESTED ON PHYSICAL LINUX`

`getevent -lp` on the live tablet confirms **6 input devices**:

| Event Node | Name | Observed Hardware / Driver | Linux Driver Requirement |
|---|---|---|---|
| `/dev/input/event2` | `"NVTCapacitiveTouchScreen"` | Novatek SPI touchscreen (`12000×19200` raw coords); `nvt_36523n.ko` loaded | `nvt_36523n.ko` + `novatek_ts_*.bin` firmware (`/lib/firmware/`) |
| `/dev/input/event3` | `"lenovo-stylus"` | Stylus input alongside Novatek touch | `nvt_36523n.ko` stylus events |
| `/dev/input/event0` | `"mtk-pmic-keys"` | Power / PMIC keys | `mtk-pmic-keys` (`mt6358` MFD) |
| `/dev/input/event1` | `"mtk-kpd"` | Volume keypad | `mtk-kpd` (`keyboard-matrix` / `mt6768`) |
| `/dev/input/event4` | `"mt6768-mt6358 Headset Jack"` | 3.5mm jack detection (`mt6358_accdet.ko`) | `mt6768_mt6358.ko` + `mt6358_accdet.ko` |
| `/dev/input/event5` | `"hall_irq"` | Magnetic folio/cover Hall sensor | GPIO/IRQ key driver |
| *(i2c-hid)* | `i2c_hid.ko` loaded | Folio keyboard (`hid-over-i2c` `@60` in DT, not attached during dump) | `i2c-hid` + `hid-generic` |
