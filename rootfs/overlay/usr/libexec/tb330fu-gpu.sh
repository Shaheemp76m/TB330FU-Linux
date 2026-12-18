#!/bin/sh
# TB330FU GPU bring-up: load Panfrost (Mali-G52 MC2) and switch simpledrm to kmsro ("mediatek" + gpu_sync=1).
set -eu

MOD="/usr/lib/tb330fu/modules/panfrost.ko"
STATE_DIR="/var/lib/tb330fu"
NO_FLAG="$STATE_DIR/no-gpu"
STARTED_FLAG="$STATE_DIR/gpu-started"

if [ -f "$NO_FLAG" ]; then
    echo "tb330fu-gpu: disabled by $NO_FLAG, skipping"
    exit 0
fi

mkdir -p "$STATE_DIR"
if [ -f "$STARTED_FLAG" ]; then
    echo "tb330fu-gpu: previous boot did not survive 120s after GPU init; disabling via $NO_FLAG"
    touch "$NO_FLAG"
    rm -f "$STARTED_FLAG"
    exit 0
fi

touch "$STARTED_FLAG"
systemd-run --quiet --unit=tb330fu-gpu-clear --on-active=120s /usr/bin/rm -f "$STARTED_FLAG" || true

if [ ! -d /sys/module/panfrost ]; then
    insmod "$MOD"
fi

i=0
while [ ! -c /dev/dri/renderD128 ] && [ "$i" -lt 100 ]; do
    i=$((i + 1))
    sleep 0.1
done

if [ ! -c /dev/dri/renderD128 ]; then
    echo "tb330fu-gpu: /dev/dri/renderD128 did not appear" >&2
    exit 1
fi

if [ -w /sys/module/simpledrm/parameters/drm_name ]; then
    printf 'mediatek' > /sys/module/simpledrm/parameters/drm_name
fi
if [ -w /sys/module/simpledrm/parameters/gpu_sync ]; then
    printf '1' > /sys/module/simpledrm/parameters/gpu_sync
fi

echo "tb330fu-gpu: Panfrost ready (drm_name=$(cat /sys/module/simpledrm/parameters/drm_name 2>/dev/null || echo unknown), gpu_sync=$(cat /sys/module/simpledrm/parameters/gpu_sync 2>/dev/null || echo unknown))"
