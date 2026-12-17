#!/bin/sh
set -e
M=/usr/local/lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/extra

if [ -e /var/lib/tb330fu/no-bt ]; then
    echo "TB330FU BT: skipped (/var/lib/tb330fu/no-bt exists)"
    exit 0
fi

for m in bluetooth.ko bt_drv_connac1x.ko; do
    mod_name=${m%.ko}
    lsmod | grep -q "^${mod_name} " || insmod "$M/$m"
done

systemctl start --no-block tb330fu-btd.service

i=0
while [ ! -e /sys/class/bluetooth/hci0 ] && [ "$i" -lt 15 ]; do
    i=$((i + 1))
    sleep 1
done
[ -e /sys/class/bluetooth/hci0 ] || {
    echo "TB330FU BT: hci0 did not appear within 15s" >&2
    exit 1
}
