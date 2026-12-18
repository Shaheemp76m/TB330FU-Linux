#!/bin/sh
# TB330FU CPU frequency scaling bring-up (vendor cpufreq_v2 stack: SSPM + CPU_DVFS + ppmtemp)
set -eu

MODDIR="/usr/lib/tb330fu/cpufreq"
STATE_DIR="/var/lib/tb330fu"
NO_FLAG="$STATE_DIR/no-cpufreq"
STARTED_FLAG="$STATE_DIR/cpufreq-started"

if [ -f "$NO_FLAG" ]; then
    echo "tb330fu-cpufreq: disabled by $NO_FLAG, skipping"
    exit 0
fi

mkdir -p "$STATE_DIR"
if [ -f "$STARTED_FLAG" ]; then
    echo "tb330fu-cpufreq: previous boot did not survive 120s after cpufreq init; disabling via $NO_FLAG"
    touch "$NO_FLAG"
    rm -f "$STARTED_FLAG"
    exit 0
fi

touch "$STARTED_FLAG"
systemd-run --quiet --unit=tb330fu-cpufreq-clear --on-active=120s /usr/bin/rm -f "$STARTED_FLAG" || true

load_mod() {
    mod="$1"
    sysname=$(printf '%s' "$mod" | tr '-' '_')
    if [ -d "/sys/module/$sysname" ]; then
        return 0
    fi
    if [ -f "$MODDIR/$mod.ko" ]; then
        insmod "$MODDIR/$mod.ko"
    else
        i=0
        while [ ! -d "/sys/module/$sysname" ] && [ "$i" -lt 150 ]; do
            i=$((i + 1))
            sleep 0.1
        done
        if [ ! -d "/sys/module/$sysname" ]; then
            modprobe "$mod"
        fi
    fi
}

for m in \
    emimpu \
    pmic_lbat_service \
    pmic_lvsys_notify \
    mtk_low_battery_throttling \
    sspm_v1 \
    mtk_cpuhp \
    mtk_mdpm_v1 \
    mtk_dynamic_loading_throttling \
    mtk_pbm \
    mtk_battery_oc_throttling \
    mediatek_static_power \
    Upower \
    mtk_ppm_v3 \
    tb330fu_ppmtemp \
    CPU_DVFS
do
    load_mod "$m"
done

if [ -r /sys/class/thermal/thermal_zone0/temp ] && [ -w /sys/module/tb330fu_ppmtemp/parameters/cpu_temp_mc ]; then
    tz0=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || true)
    case "$tz0" in
        ''|*[!0-9-]*) ;;
        *) printf '%s' "$tz0" > /sys/module/tb330fu_ppmtemp/parameters/cpu_temp_mc 2>/dev/null || true ;;
    esac
fi

echo "tb330fu-cpufreq: loaded CPU_DVFS stack"
