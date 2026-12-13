#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# TB330FU-Linux stage1: diagnostic & failure-resilient early-boot script.
# Tracks observable boot stages, validates rootfs before switch_root, and
# enters TB330FU-Linux RECOVERY MODE on any discovery/mount/validation failure.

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
MMC_DISCOVERY_TIMEOUT="${MMC_DISCOVERY_TIMEOUT:-10}"

LAST_STAGE="04_KERNEL_HANDOFF"
DIAG_INITRAMFS="FAIL"
DIAG_STORAGE="FAIL"
DIAG_ROOTFS="FAIL"
DIAG_MOUNT="FAIL"
DIAG_INIT="FAIL"

bb() {
	/bin/busybox "$@"
}

kmsg() {
	echo "TB330FU STAGE1: $*" > "$DEV_ROOT/kmsg" 2>/dev/null || true
}

con() {
	echo "$*" > "$DEV_ROOT/console" 2>/dev/null || echo "$*"
}

set_stage() {
	LAST_STAGE="$1"
	kmsg "stage=$LAST_STAGE"
}

cmdline_param() {
	key="$1"
	[ -r /proc/cmdline ] || return 1
	for tok in $(bb cat /proc/cmdline 2>/dev/null); do
		case "$tok" in
			"$key="*) echo "${tok#*=}"; return 0 ;;
			"$key")   echo "1"; return 0 ;;
		esac
	done
	return 1
}

recovery_mode() {
	reason="$1"
	kmsg "RECOVERY MODE: stage=$LAST_STAGE reason=$reason"
	con ""
	con "========================================"
	con "TB330FU-Linux — RECOVERY MODE"
	con "========================================"
	con "BOOT FAILED"
	con ""
	con "Last successful stage: $LAST_STAGE"
	con "Failure: $reason"
	con ""
	con "Diagnostics:"
	con "  [ OK ] Kernel started"
	con "  [ $DIAG_INITRAMFS ] Initramfs started"
	con "  [ $DIAG_STORAGE ] Storage controller / device detected"
	con "  [ $DIAG_ROOTFS ] Expected root filesystem found"
	con "  [ $DIAG_MOUNT ] Root filesystem mounted"
	con "  [ $DIAG_INIT ] /sbin/init validated"
	con ""

	if [ "$(cmdline_param tb330fu.test_noninteractive || true)" = "1" ]; then
		con "Non-interactive test mode: halting cleanly."
		while :; do bb sleep 60; done
	fi

	while :; do
		con "Available actions:"
		con "  1. Open emergency shell"
		con "  2. Inspect block devices"
		con "  3. Inspect filesystem information"
		con "  4. View kernel logs (last 30 lines)"
		con "  5. Inspect boot configuration (/proc/cmdline)"
		con "  6. Reboot"
		printf "Select [1-6]: " > "$DEV_ROOT/console" 2>/dev/null || printf "Select [1-6]: "
		read -r choice < "$DEV_ROOT/console" 2>/dev/null || choice="1"
		case "$choice" in
			1)
				con "Starting BusyBox emergency shell (type 'exit' to return to menu)..."
				/bin/busybox setsid /bin/busybox cttyhack /bin/busybox sh < "$DEV_ROOT/console" > "$DEV_ROOT/console" 2>&1 || true
				;;
			2)
				bb cat /proc/partitions > "$DEV_ROOT/console" 2>&1 || true
				bb ls -l "$DEV_ROOT"/vd* "$DEV_ROOT"/mmcblk* 2>/dev/null > "$DEV_ROOT/console" || true
				;;
			3)
				bb mount > "$DEV_ROOT/console" 2>&1 || true
				bb df -h > "$DEV_ROOT/console" 2>&1 || true
				;;
			4)
				bb dmesg | bb tail -n 30 > "$DEV_ROOT/console" 2>&1 || true
				;;
			5)
				bb cat /proc/cmdline > "$DEV_ROOT/console" 2>&1 || true
				;;
			6)
				con "Rebooting..."
				bb reboot -f
				;;
			*)
				con "Invalid selection."
				;;
		esac
	done
}

make_static_nodes() {
	bb mkdir -p "$DEV_ROOT" "$DEV_ROOT/pts"
	# CRITICAL: Create /dev/null FIRST with NO 2>/dev/null redirection.
	bb rm -f "$DEV_ROOT/null"
	bb mknod "$DEV_ROOT/null" c 1 3 || true
	bb chmod 666 "$DEV_ROOT/null" || true

	bb mknod "$DEV_ROOT/kmsg"    c 1 11 2>/dev/null || true
	bb mknod "$DEV_ROOT/console" c 5 1  2>/dev/null || true
	bb mknod "$DEV_ROOT/tty"     c 5 0  2>/dev/null || true
	bb mknod "$DEV_ROOT/ttyAMA0" c 204 64 2>/dev/null || true
	bb mknod "$DEV_ROOT/ptmx"    c 5 2  2>/dev/null || true
	bb mknod "$DEV_ROOT/zero"    c 1 5  2>/dev/null || true
	bb mknod "$DEV_ROOT/random"  c 1 8  2>/dev/null || true
	bb mknod "$DEV_ROOT/urandom" c 1 9  2>/dev/null || true

	bb chmod 600 "$DEV_ROOT/kmsg" "$DEV_ROOT/console" 2>/dev/null || true
	bb chmod 666 "$DEV_ROOT/tty" "$DEV_ROOT/ttyAMA0" "$DEV_ROOT/ptmx" "$DEV_ROOT/zero" \
		"$DEV_ROOT/random" "$DEV_ROOT/urandom" 2>/dev/null || true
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

load_early_modules() {
	[ -r "$MODULES_LIST" ] || return 0
	kmsg "loading early modules from $MODULES_LIST"
	while IFS= read -r module || [ -n "$module" ]; do
		case "$module" in
			''|'#'*) continue ;;
		esac
		[ -f "$MODULE_DIR/$module" ] || { kmsg "missing module: $module"; return 1; }
		bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg" || module_loaded "$module" || return 1
	done < "$MODULES_LIST"
}

find_sysfs_block_node() {
	target_name="$1"
	for dev_file in "$SYSFS_ROOT"/class/block/"$target_name"/dev; do
		[ -r "$dev_file" ] || continue
		maj_min="$(bb cat "$dev_file" 2>/dev/null)"
		maj="${maj_min%:*}"
		min="${maj_min#*:}"
		if [ -n "$maj" ] && [ -n "$min" ]; then
			[ -b "$DEV_ROOT/$target_name" ] || bb mknod "$DEV_ROOT/$target_name" b "$maj" "$min"
			echo "$DEV_ROOT/$target_name"
			return 0
		fi
	done
	return 1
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

validate_and_mount_root() {
	blk_dev="$1"
	[ -b "$blk_dev" ] || { kmsg "not a block device: $blk_dev"; return 1; }
	DIAG_ROOTFS="OK"
	set_stage "07_ROOT_DETECTED"

	bb mount -t ext4 -o rw,noatime "$blk_dev" /newroot 2>"$DEV_ROOT/kmsg" || return 1
	DIAG_MOUNT="OK"
	set_stage "09_ROOT_MOUNTED"

	for d in etc bin proc sys dev; do
		[ -d "/newroot/$d" ] || {
			kmsg "missing essential directory /$d on $blk_dev"
			bb umount /newroot 2>/dev/null || true
			return 1
		}
	done

	if [ ! -x /newroot/sbin/init ]; then
		init_target="$(bb readlink /newroot/sbin/init 2>/dev/null || true)"
		case "$init_target" in
			/*)
				if [ ! -x "/newroot$init_target" ]; then
					kmsg "missing executable /sbin/init ($init_target) on $blk_dev"
					bb umount /newroot 2>/dev/null || true
					return 1
				fi
				;;
			*)
				kmsg "missing executable /sbin/init on $blk_dev"
				bb umount /newroot 2>/dev/null || true
				return 1
				;;
		esac
	fi

	DIAG_INIT="OK"
	set_stage "08_ROOT_VALIDATED"
	return 0
}

main() {
	mount_early || recovery_mode "Early filesystem mount (/proc,/sys,/dev) failed"
	DIAG_INITRAMFS="OK"
	set_stage "05_INITRAMFS_START"

	load_early_modules || recovery_mode "Early kernel module loading failed"

	root_override="$(cmdline_param root || true)"
	root_dev=""

	if [ -n "$root_override" ]; then
		blk_name="${root_override#/dev/}"
		if blk="$(find_sysfs_block_node "$blk_name")"; then
			DIAG_STORAGE="OK"
			set_stage "06_STORAGE_DISCOVERY"
			root_dev="$blk"
		else
			recovery_mode "Configured root device '$root_override' not found"
		fi
	else
		if blk="$(find_controller_part_node "$INTERNAL_MMC_CONTROLLER" "$INTERNAL_ROOT_PART")"; then
			DIAG_STORAGE="OK"
			set_stage "06_STORAGE_DISCOVERY"
			root_dev="$blk"
		elif blk="$(find_controller_part_node "$SD_MMC_CONTROLLER" "$SD_ROOT_PART")"; then
			DIAG_STORAGE="OK"
			set_stage "06_STORAGE_DISCOVERY"
			root_dev="$blk"
		else
			recovery_mode "No internal eMMC or SD storage controller/partition found"
		fi
	fi

	validate_and_mount_root "$root_dev" || recovery_mode "Root filesystem mount or validation failed on $root_dev"

	set_stage "10_SWITCH_ROOT"
	con "[ OK ] Initramfs started"
	con "[ OK ] Root filesystem mounted ($root_dev)"
	con "[ OK ] Switching to /sbin/init"

	bb mount --move "$DEV_ROOT" /newroot/dev || recovery_mode "Failed to move /dev"
	bb mount --move "$SYSFS_ROOT" /newroot/sys || recovery_mode "Failed to move /sys"
	bb mount --move /proc /newroot/proc || recovery_mode "Failed to move /proc"

	exec /bin/busybox switch_root /newroot /sbin/init
	recovery_mode "switch_root to /sbin/init failed"
}

main "$@"
