#!/bin/sh
set -e
M=/usr/local/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra
N=/var/lib/tb330fu/nvram/WIFI
P=/run/tb330fu/prop

if [ -e /var/lib/tb330fu/no-wifi ]; then
    echo "TB330FU WIFI: skipped (/var/lib/tb330fu/no-wifi exists)"
    exit 0
fi

if [ -d /sys/class/net/wlan0 ]; then
    exit 0
fi

for m in cfg80211.ko pmic_lbat_service.ko pmic_lvsys_notify.ko mtk_low_battery_throttling.ko connadp.ko conn_md_drv.ko btif_drv.ko emimpu.ko mtk_disp_notify.ko wmt_drv.ko; do
    mod_name=${m%.ko}
    lsmod | grep -q "^${mod_name} " || insmod "$M/$m"
done

mkdir -p "$P"
if [ "$(cat "$P/vendor.connsys.driver.ready" 2>/dev/null)" != "yes" ]; then
    sleep 1
    rm -rf "$P"
    mkdir -p "$P"
    /usr/bin/python3 /usr/local/sbin/tb330fu-wmt-loader
fi
systemctl start --no-block tb330fu-wmt-launcher.service

i=0
while [ ! -e "$P/vendor.connsys.launcher.ready" ] && [ "$i" -lt 25 ]; do
    i=$((i + 1))
    sleep 1
done
if [ "$(cat "$P/vendor.connsys.launcher.ready" 2>/dev/null)" != "yes" ]; then
    echo "TB330FU WIFI: CONNSYS power-on failed or timed out" >&2
    exit 1
fi

for m in wmt_chrdev_wifi.ko wlan_drv_gen4m_6768.ko; do
    mod_name=${m%.ko}
    lsmod | grep -q "^${mod_name} " || insmod "$M/$m"
done

if [ ! -d /sys/class/net/wlan0 ]; then
    /usr/bin/python3 /usr/local/sbin/tb330fu-wlan-nvram "$N"
    echo 1 > /dev/wmtWifi
fi
