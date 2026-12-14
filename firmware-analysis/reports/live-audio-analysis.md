# Live Audio Hardware Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (`PERMISSION DENIED` on `/proc/asound/cards`) / `NOT TESTED ON PHYSICAL LINUX`

- **`/proc/asound/cards`:** `PERMISSION DENIED` via unprivileged ADB; `/sys/class/sound/` (`30` lines) and `/proc/modules` confirm the exact ASoC stack:
  - **Machine driver:** `mt6768_mt6358.ko`
  - **Platform AFE:** `snd_soc_mt6768_afe.ko`
  - **PMIC Codec & Jack:** `snd_soc_mt6358.ko` + `mt6358_accdet.ko` (`mt6768-mt6358 Headset Jack` on `event4`)
  - **Smart Speaker Amplifiers:** `snd_soc_aw883xx.ko` + `mtk_sp_spk_amp.ko` (4× Awinic `aw883xx_smartpa` in DT, requiring `aw883xx_acf.bin` / `awinic_params.bin` in `/lib/firmware/`)
  - **BT SCO:** `mtk_btcvsd.ko`
- **Linux Implication:** Requires ALSA UCM2 profile + PipeWire/WirePlumber routing once `mt6768_mt6358.ko` and `snd_soc_aw883xx.ko` probe (`NOT TESTED ON PHYSICAL LINUX`).
