#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# TB330FU-Linux stage1: first userspace script inside the vendor_boot ramdisk.
# Sets up minimal /dev (creating /dev/null first without redirection), loads
# early MediaTek platform/MMC modules, discovers the Linux root partition on
# internal eMMC (11230000.mmc) or SD fallback (11240000.mmc), and switch_roots
# into /sbin/init (systemd).

PATH=/bin:/sbin
export PATH

INTERNAL_MMC_CONTROLLER="11230000.mmc"
SD_MMC_CONTROLLER="11240000.mmc"
INTERNAL_ROOT_PART="${INTERNAL_ROOT_PART:-52}"
SD_ROOT_PART="${SD_ROOT_PART:-1}"
MODULE_DIR="/lib/modules"
MODULES_LIST="${MODULES_LIST:-$MODULE_DIR/modules.load}"
SYSFS_ROOT="${SYSFS_ROOT:-/sys}"
DEV_ROOT="${DEV_ROOT:-/dev}"
MMC_DISCOVERY_TIMEOUT="${MMC_DISCOVERY_TIMEOUT:-30}"

bb() {
	/bin/busybox "$@"
}

kmsg() {
	echo "TB330FU STAGE1: $*" > "$DEV_ROOT/kmsg" 2>/dev/null || \
		echo "TB330FU STAGE1: $*" > "$DEV_ROOT/console" 2>/dev/null || true
}

panic_halt() {
	kmsg "FATAL: $*"
	while :; do
		bb sleep 60
	done
}

make_static_nodes() {
	bb mkdir -p "$DEV_ROOT" "$DEV_ROOT/pts"
	# CRITICAL: Create /dev/null FIRST with NO 2>/dev/null redirection.
	# Redirecting to /dev/null on a fresh tmpfs creates a regular file,
	# causing mknod to fail with EEXIST and breaking systemd PrivateDevices=yes.
	bb rm -f "$DEV_ROOT/null"
	bb mknod "$DEV_ROOT/null" c 1 3 || true
	bb chmod 666 "$DEV_ROOT/null" || true

	bb mknod "$DEV_ROOT/kmsg"    c 1 11 2>/dev/null || true
	bb mknod "$DEV_ROOT/console" c 5 1  2>/dev/null || true
	bb mknod "$DEV_ROOT/tty"     c 5 0  2>/dev/null || true
	bb mknod "$DEV_ROOT/ptmx"    c 5 2  2>/dev/null || true
	bb mknod "$DEV_ROOT/zero"    c 1 5  2>/dev/null || true
	bb mknod "$DEV_ROOT/random"  c 1 8  2>/dev/null || true
	bb mknod "$DEV_ROOT/urandom" c 1 9  2>/dev/null || true

	bb chmod 600 "$DEV_ROOT/kmsg" "$DEV_ROOT/console" 2>/dev/null || true
	bb chmod 666 "$DEV_ROOT/tty" "$DEV_ROOT/ptmx" "$DEV_ROOT/zero" \
		"$DEV_ROOT/random" "$DEV_ROOT/urandom" 2>/dev/null || true

	[ -c "$DEV_ROOT/null" ] || kmsg "WARNING: /dev/null is not a char device"
}

mount_early() {
	bb mkdir -p /proc "$SYSFS_ROOT" "$DEV_ROOT" "$DEV_ROOT/pts" /newroot
	bb mount -t proc proc /proc || return 1
	bb mount -t sysfs sysfs "$SYSFS_ROOT" || return 1
	bb mount -t tmpfs -o mode=0755,nosuid tmpfs "$DEV_ROOT" || return 1
	make_static_nodes || return 1
	bb mount -t devpts -o mode=0620,ptmxmode=0666 devpts "$DEV_ROOT/pts" || return 1
}

module_loaded() {
	modname="${1%.ko}"
	modname="$(echo "$modname" | bb tr '-' '_')"
	[ -d "$SYSFS_ROOT/module/$modname" ]
}

load_one_module() {
	module="$1"
	if [ ! -f "$MODULE_DIR/$module" ]; then
		kmsg "missing module: $module"
		return 1
	fi
	if bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg"; then
		return 0
	fi
	if module_loaded "$module"; then
		return 0
	fi
	kmsg "FAILED to insmod $module"
	return 1
}

load_early_modules() {
	[ -r "$MODULES_LIST" ] || { kmsg "no $MODULES_LIST"; return 1; }
	failed=0
	kmsg "loading early modules from $MODULES_LIST"
	while IFS= read -r module || [ -n "$module" ]; do
		case "$module" in
			''|'#'*) continue ;;
		esac
		load_one_module "$module" || failed=1
	done < "$MODULES_LIST"
	[ "$failed" -eq 0 ]
}

wait_driver() {
	device="$1"
	expected="$2"
	timeout="$3"
	count=0
	while [ "$count" -lt "$timeout" ]; do
		link="$SYSFS_ROOT/bus/platform/devices/$device/driver"
		if [ -L "$link" ]; then
			observed="$(bb basename "$(bb readlink "$link" 2>/dev/null)")"
			if [ "$observed" = "$expected" ]; then
				return 0
			fi
		fi
		count=$((count + 1))
		bb sleep 1
	done
	kmsg "provider timeout: $device ($expected)"
	return 1
}

wait_mt6768_providers() {
	wait_driver 10000000.topckgen clk-mt6768 20 || return 1
	wait_driver 10001000.infracfg_ao clk-mt6768 20 || return 1
	wait_driver 10005000.pinctrl mt6768-pinctrl 20 || return 1
	wait_driver 10012000.dvfsrc mtk-dvfsrc 20 || return 1
	wait_driver mt6358-regulator mt6358-regulator 20 || return 1
}

find_controller_part_node() {
	controller="$1"
	part_num="$2"
	count=0
	while [ "$count" -lt "$MMC_DISCOVERY_TIMEOUT" ]; do
		for dev_file in "$SYSFS_ROOT"/bus/platform/devices/"$controller"/mmc_host/mmc*/mmc*:*/block/mmcblk*/*p"$part_num"/dev; do
			[ -r "$dev_file" ] || continue
			maj_min="$(bb cat "$dev_file" 2>/dev/null)"
			maj="${maj_min%:*}"
			min="${maj_min#*:}"
			part_name="$(bb basename "$(bb dirname "$dev_file")")"
			if [ -n "$maj" ] && [ -n "$min" ]; then
				[ -b "$DEV_ROOT/$part_name" ] || bb mknod "$DEV_ROOT/$part_name" b "$maj" "$min"
				echo "$DEV_ROOT/$part_name"
				return 0
			fi
		done
		count=$((count + 1))
		bb sleep 1
	done
	return 1
}

try_mount_root() {
	blk_dev="$1"
	bb mount -t ext4 -o rw,noatime "$blk_dev" /newroot 2>"$DEV_ROOT/kmsg" || return 1
	if [ -x /newroot/sbin/init ]; then
		return 0
	fi
	kmsg "missing executable /sbin/init on $blk_dev"
	bb umount /newroot 2>/dev/null || true
	return 1
}

main() {
	mount_early || panic_halt "mount_early failed"
	kmsg "early filesystems mounted"

	load_early_modules || panic_halt "early module loading failed"
	wait_mt6768_providers || panic_halt "platform providers not ready"

	root_dev=""
	if blk="$(find_controller_part_node "$INTERNAL_MMC_CONTROLLER" "$INTERNAL_ROOT_PART")"; then
		kmsg "probing internal root $blk"
		if try_mount_root "$blk"; then
			root_dev="$blk"
		fi
	fi

	if [ -z "$root_dev" ]; then
		if blk="$(find_controller_part_node "$SD_MMC_CONTROLLER" "$SD_ROOT_PART")"; then
			kmsg "probing SD fallback root $blk"
			if try_mount_root "$blk"; then
				root_dev="$blk"
			fi
		fi
	fi

	[ -n "$root_dev" ] || panic_halt "no usable Linux root found"
	kmsg "switching root to $root_dev"

	bb mount --move "$DEV_ROOT" /newroot/dev || panic_halt "move /dev failed"
	bb mount --move "$SYSFS_ROOT" /newroot/sys || panic_halt "move /sys failed"
	bb mount --move /proc /newroot/proc || panic_halt "move /proc failed"

	exec /bin/busybox switch_root /newroot /sbin/init
	panic_halt "switch_root failed"
}

main "$@"
