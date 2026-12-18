#!/bin/sh
# TB330FU native touchscreen bring-up: MT6768 SPI0 + Novatek NT36523N
set -eu

T=/usr/lib/tb330fu/touch

ins() {
	mod="$1"
	name=$(basename "$mod" .ko | tr - _)
	[ -d "/sys/module/$name" ] && return 0
	[ -r "$T/$mod" ] || {
		echo "TB330FU touch: missing $T/$mod" >&2
		return 1
	}
	insmod "$T/$mod"
}

ins mtk_disp_notify.ko
ins hq_kallsyms.ko
ins hqsys_pcba.ko
ins hqsysfs.ko
ins i2c-hid.ko
ins spi-mt65xx.ko
ins nvt_36523n.ko
