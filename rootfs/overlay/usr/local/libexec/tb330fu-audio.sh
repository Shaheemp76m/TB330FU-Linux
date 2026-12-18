#!/bin/sh
set -e
M=/usr/local/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra

if [ -e /var/lib/tb330fu/no-audio ]; then
    echo "TB330FU audio: skipped (/var/lib/tb330fu/no-audio exists)"
    exit 0
fi

for m in tb330fu_spmstub.ko nvmem-mt635x-efuse.ko mtk-afe-external.ko snd-soc-mtk-common.ko snd-soc-mt6768-afe.ko mt6358-accdet.ko snd-soc-mt6358.ko mtk-sp-spk-amp.ko snd-soc-aw883xx.ko mtk-btcvsd.ko mt6768-mt6358.ko; do
    mod_name=$(printf '%s' "${m%.ko}" | tr - _)
    lsmod | grep -q "^${mod_name} " || insmod "$M/$m"
done

i=0
while ! grep -q '[0-9]' /proc/asound/cards 2>/dev/null && [ "$i" -lt 20 ]; do
    i=$((i + 1))
    sleep 1
done

chgrp -R audio /dev/snd 2>/dev/null || true
chmod 0660 /dev/snd/* 2>/dev/null || true

amixer -c 0 sset "I2S1_CH1 DL1_CH1" off >/dev/null 2>&1 || true
amixer -c 0 sset "I2S1_CH2 DL1_CH2" off >/dev/null 2>&1 || true
amixer -c 0 sset "I2S1_HD_Mux" Low_Jitter >/dev/null 2>&1 || true
amixer -c 0 sset "I2S1_CH1 DL3_CH1" on >/dev/null 2>&1 || true
amixer -c 0 sset "I2S1_CH2 DL3_CH2" on >/dev/null 2>&1 || true
amixer -c 0 sset "Ext_Speaker_Amp" on >/dev/null 2>&1 || true
for n in 0 1 2 3; do
    amixer -c 0 sset "aw_dev_${n}_switch" Enable >/dev/null 2>&1 || true
    amixer -c 0 sset "aw_dev_${n}_rx_volume" 40 >/dev/null 2>&1 || true
done
