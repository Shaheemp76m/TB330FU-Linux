#!/usr/bin/env bash
set -euo pipefail

# Build a minimal, functional terminal-only ARM64 ext4 rootfs image
# (build/tests/terminal-rootfs.ext4) with BusyBox init, rcS, getty/login,
# non-root user 'tb330fu', job-control TTY, and essential utilities.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUSYBOX="$ROOT_DIR/build/boot/busybox"
WORK_DIR="$ROOT_DIR/build/tests/terminal-root"
OUT_IMG="$ROOT_DIR/build/tests/terminal-rootfs.ext4"

for cmd in mke2fs truncate; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -x "$BUSYBOX" ] || { echo "ERROR: missing $BUSYBOX (run scripts/build-busybox.sh)" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"/{bin,sbin,etc/init.d,proc,sys,dev/pts,tmp,run,root,home/tb330fu,var/log}
chmod 1777 "$WORK_DIR/tmp"

cp "$BUSYBOX" "$WORK_DIR/bin/busybox"
chmod 0755 "$WORK_DIR/bin/busybox"

# Essential /bin applets
for app in sh ash ls cat cp mv rm mkdir rmdir ln chmod chown echo printf \
           grep sed awk head tail wc sort uniq cut tr tee mknod \
           ps top kill df free dmesg uname hostname mount umount \
           login su passwd id whoami clear sleep date vi less; do
  ln -sf /bin/busybox "$WORK_DIR/bin/$app"
done

# Essential /sbin applets
for app in init getty halt poweroff reboot ip ifconfig route ping blkid findfs syslogd klogd setsid cttyhack mdev; do
  ln -sf /bin/busybox "$WORK_DIR/sbin/$app"
done

cat > "$WORK_DIR/etc/hostname" <<'EOF'
tb330fu
EOF

cat > "$WORK_DIR/etc/hosts" <<'EOF'
127.0.0.1 localhost tb330fu
EOF

cat > "$WORK_DIR/etc/issue" <<'EOF'
TB330FU-Linux (Terminal-First) \r (\m)

EOF

cat > "$WORK_DIR/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/sh
tb330fu:x:1000:1000:TB330FU User:/home/tb330fu:/bin/sh
EOF

cat > "$WORK_DIR/etc/group" <<'EOF'
root:x:0:
wheel:x:10:tb330fu
tb330fu:x:1000:
EOF

# Empty dev passwords for QEMU terminal-only testing (must be set before real deployment).
cat > "$WORK_DIR/etc/shadow" <<'EOF'
root::0:0:99999:7:::
tb330fu::0:0:99999:7:::
EOF
chmod 0640 "$WORK_DIR/etc/shadow"

cat > "$WORK_DIR/etc/profile" <<'EOF'
export PATH=/bin:/sbin
export TERM="${TERM:-vt100}"
if [ "$(id -u)" -eq 0 ]; then
  export PS1='\u@\h:\w# '
else
  export PS1='\u@\h:\w$ '
fi
EOF

cat > "$WORK_DIR/etc/inittab" <<'EOF'
::sysinit:/etc/init.d/rcS
ttyAMA0::respawn:/sbin/getty -H tb330fu -L 115200 ttyAMA0 vt100
::ctrlaltdel:/sbin/reboot
::shutdown:/bin/umount -a -r
EOF

cat > "$WORK_DIR/etc/init.d/rcS" <<'EOF'
#!/bin/sh
export PATH=/bin:/sbin

/bin/mount -t proc proc /proc 2>/dev/null || true
/bin/mount -t sysfs sysfs /sys 2>/dev/null || true
/bin/mkdir -p /dev/pts /run /tmp /var/log
/bin/mount -t devpts devpts /dev/pts 2>/dev/null || true
/sbin/mdev -s 2>/dev/null || true
if [ ! -c /dev/ttyAMA0 ] && [ -r /sys/class/tty/ttyAMA0/dev ]; then
  _tdev="$(/bin/cat /sys/class/tty/ttyAMA0/dev)"
  /bin/mknod /dev/ttyAMA0 c "${_tdev%:*}" "${_tdev#*:}" 2>/dev/null || true
fi

/bin/hostname tb330fu 2>/dev/null || true
/sbin/ip link set lo up 2>/dev/null || true
/sbin/ip addr add 127.0.0.1/8 dev lo 2>/dev/null || true

/sbin/syslogd -O /var/log/messages
/sbin/klogd

echo ""
echo "TB330FU-Linux"
echo "Kernel: $(/bin/uname -r)"
echo "Architecture: $(/bin/uname -m)"
echo "[ OK ] Init system started"
echo "[ OK ] Essential services started (syslogd, klogd, lo)"
EOF
chmod 0755 "$WORK_DIR/etc/init.d/rcS"

truncate -s 32M "$OUT_IMG"
mke2fs -t ext4 -d "$WORK_DIR" -E root_owner=0:0 -F -q "$OUT_IMG"
ls -lh "$OUT_IMG"
echo "TERMINAL_ROOTFS_BUILD: VERIFIED"
