#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# TB330FU-Linux stage1: diagnostic & failure-resilient early-boot script (Stage 11).
# Tracks ordered boot stages, supports /dev/*, UUID=, PARTUUID=, LABEL= root selection,
# validates ext4 + /sbin/init + dynamic linker before switch_root, hands off boot log
# to /newroot/run/tb330fu-boot.log, and enters non-destructive Emergency Recovery on failure.

PATH=/bin:/sbin
export PATH

INTERNAL_MMC_CONTROLLER="11230000.mmc"
SD_MMC_CONTROLLER="11240000.mmc"
INTERNAL_ROOT_PART="${INTERNAL_ROOT_PART:-52}"
SD_ROOT_PART="${SD_ROOT_PART:-1}"
MODULE_DIR="/lib/modules"
MODULES_LIST="${MODULES_LIST:-$MODULE_DIR/modules.load.early}"
KPOC_INIT="/bin/tb330fu-kpoc-init"
KPOC_MODULES_LIST="$MODULE_DIR/modules.load.kpoc"
SYSFS_ROOT="${SYSFS_ROOT:-/sys}"
DEV_ROOT="${DEV_ROOT:-/dev}"
MMC_DISCOVERY_TIMEOUT="${MMC_DISCOVERY_TIMEOUT:-15}"
INITRAMFS_VERSION="tb330fu-stage1-23.0"

BOOT_LOG="/dev/.tb330fu-boot.log"
BOOT_ID=""
LAST_STAGE="01_KERNEL_STARTED"
ERR_CODE="NONE"
DIAG_INITRAMFS="FAIL"
DIAG_STORAGE="FAIL"
DIAG_ROOTFS="FAIL"
DIAG_MOUNT="FAIL"
DIAG_INIT="FAIL"

bb() {
	/bin/busybox "$@"
}

log_boot() {
	[ -w "$BOOT_LOG" ] || [ -d "$DEV_ROOT" ] || return 0
	echo "$*" >> "$BOOT_LOG" 2>/dev/null || true
}

kmsg() {
	echo "TB330FU STAGE1: $*" > "$DEV_ROOT/kmsg" 2>/dev/null || true
	log_boot "STAGE1: $*"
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

make_static_nodes() {
	bb mkdir -p "$DEV_ROOT" "$DEV_ROOT/pts"
	# Create /dev/null FIRST with NO 2>/dev/null redirection.
	bb rm -f "$DEV_ROOT/null"
	bb mknod "$DEV_ROOT/null" c 1 3 || true
	bb chmod 666 "$DEV_ROOT/null" || true

	[ -c "$DEV_ROOT/kmsg" ]    || bb mknod "$DEV_ROOT/kmsg"    c 1 11 2>/dev/null || true
	[ -c "$DEV_ROOT/console" ] || bb mknod "$DEV_ROOT/console" c 5 1  2>/dev/null || true
	[ -c "$DEV_ROOT/tty" ]     || bb mknod "$DEV_ROOT/tty"     c 5 0  2>/dev/null || true
	[ -c "$DEV_ROOT/ttyAMA0" ] || bb mknod "$DEV_ROOT/ttyAMA0" c 204 64 2>/dev/null || true
	[ -c "$DEV_ROOT/ptmx" ]    || bb mknod "$DEV_ROOT/ptmx"    c 5 2  2>/dev/null || true
	[ -c "$DEV_ROOT/zero" ]    || bb mknod "$DEV_ROOT/zero"    c 1 5  2>/dev/null || true
	[ -c "$DEV_ROOT/random" ]  || bb mknod "$DEV_ROOT/random"  c 1 8  2>/dev/null || true
	[ -c "$DEV_ROOT/urandom" ] || bb mknod "$DEV_ROOT/urandom" c 1 9  2>/dev/null || true

	bb chmod 600 "$DEV_ROOT/kmsg" "$DEV_ROOT/console" 2>/dev/null || true
	bb chmod 666 "$DEV_ROOT/tty" "$DEV_ROOT/ttyAMA0" "$DEV_ROOT/ptmx" "$DEV_ROOT/zero" \
		"$DEV_ROOT/random" "$DEV_ROOT/urandom" 2>/dev/null || true
}

mount_early() {
	bb mkdir -p /proc "$SYSFS_ROOT" "$DEV_ROOT" "$DEV_ROOT/pts" /newroot
	bb mount -t proc proc /proc || return 1
	bb mount -t sysfs sysfs "$SYSFS_ROOT" || return 1
	if ! bb mount -t devtmpfs -o mode=0755,nosuid devtmpfs "$DEV_ROOT" 2>/dev/null; then
		bb mount -t tmpfs -o mode=0755,nosuid tmpfs "$DEV_ROOT" || return 1
	fi
	make_static_nodes || return 1
	bb mount -t devpts -o mode=0620,ptmxmode=0666 devpts "$DEV_ROOT/pts" || return 1
	BOOT_ID="$(bb cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo 'unknown')"
	: > "$BOOT_LOG" 2>/dev/null || true
	log_boot "BOOT_ID=$BOOT_ID"
	log_boot "KERNEL=$(bb uname -r 2>/dev/null || echo 'unknown')"
	log_boot "INITRAMFS=$INITRAMFS_VERSION"
}

module_loaded() {
	modname="${1%.ko}"
	modname="$(echo "$modname" | bb tr '-' '_')"
	[ -d "$SYSFS_ROOT/module/$modname" ]
}

load_display_modules() {
	[ -d "$SYSFS_ROOT/bus/platform/devices/1400b000.disp_ovl0" ] || return 0
	if [ -f "$MODULE_DIR/tb330fu_ovl.ko" ]; then
		kmsg "TB330FU DISP: loading tb330fu_ovl.ko (fb_base=0x7bce0000)"
		bb insmod "$MODULE_DIR/tb330fu_ovl.ko" fb_base=0x7bce0000 seq=2 dump=1 2>"$DEV_ROOT/kmsg" || kmsg "WARNING: tb330fu_ovl failed"
	fi
	if [ -f "$MODULE_DIR/tb330fu_con.ko" ]; then
		kmsg "TB330FU DISP: loading tb330fu_con.ko (fb_base=0x7bce0000)"
		bb insmod "$MODULE_DIR/tb330fu_con.ko" fb_base=0x7bce0000 rotate=1 fps=8 quiet=1 2>"$DEV_ROOT/kmsg" || kmsg "WARNING: tb330fu_con failed"
	fi
}

report_mmc_state() {
	[ -d "$SYSFS_ROOT/bus/platform/devices/$INTERNAL_MMC_CONTROLLER" ] || return 0
	_rms_drv="$(bb basename "$(bb readlink "$SYSFS_ROOT/bus/platform/devices/$INTERNAL_MMC_CONTROLLER/driver" 2>/dev/null)" 2>/dev/null || true)"
	_rms_hosts="$(bb ls "$SYSFS_ROOT/class/mmc_host" 2>/dev/null | bb tr '\n' ' ' || true)"
	_rms_blocks="$(bb ls "$SYSFS_ROOT/class/block" 2>/dev/null | bb tr '\n' ' ' || true)"
	kmsg "TB330FU MMC: $INTERNAL_MMC_CONTROLLER driver=${_rms_drv:-unbound} hosts=[${_rms_hosts:-none}] block=[${_rms_blocks:-none}]"
	[ -d "$SYSFS_ROOT/kernel/debug" ] && bb mount -t debugfs debugfs "$SYSFS_ROOT/kernel/debug" 2>/dev/null || true
	if [ -r "$SYSFS_ROOT/kernel/debug/devices_deferred" ]; then
		_rms_def_n="$(bb wc -l < "$SYSFS_ROOT/kernel/debug/devices_deferred" 2>/dev/null || echo 0)"
		kmsg "TB330FU DEFERRED: total=$_rms_def_n"
		bb head -n 10 "$SYSFS_ROOT/kernel/debug/devices_deferred" 2>/dev/null | bb tr '\t' ' ' |
		while IFS= read -r _rms_line || [ -n "$_rms_line" ]; do
			[ -n "$_rms_line" ] && kmsg "TB330FU DEFERRED: $_rms_line"
		done
	fi
}

load_early_modules() {
	if [ "$(cmdline_param tb330fu.intpol || true)" = "1" ] && [ -f "$MODULE_DIR/tb330fu_intpol.ko" ]; then
		kmsg "TB330FU MOD: loading tb330fu_intpol.ko (apply=1)"
		bb insmod "$MODULE_DIR/tb330fu_intpol.ko" apply=1 dump=1 2>"$DEV_ROOT/kmsg" || kmsg "WARNING: tb330fu_intpol failed"
	fi
	if [ ! -f "$MODULE_DIR/mtk-mmc.ko" ]; then
		kmsg "no platform mtk-mmc.ko in initramfs (QEMU/built-in kernel); skipping vendor early modules"
		return 0
	fi
	[ -r "$MODULES_LIST" ] || { kmsg "no modules list at $MODULES_LIST"; return 0; }
	kmsg "TB330FU MOD: loading early modules from $MODULES_LIST"
	loaded_mods=0
	failed_mods=0
	while IFS= read -r module || [ -n "$module" ]; do
		case "$module" in
			''|'#'*) continue ;;
		esac
		module="${module#/lib/modules/}"
		if [ ! -f "$MODULE_DIR/$module" ]; then
			kmsg "WARNING: missing early module: $module"
			failed_mods=$((failed_mods + 1))
			continue
		fi
		kmsg "TB330FU MOD: loading $module"
		if module_loaded "$module" || bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg" || module_loaded "$module"; then
			loaded_mods=$((loaded_mods + 1))
		else
			kmsg "WARNING: insmod failed for $module (continuing)"
			failed_mods=$((failed_mods + 1))
		fi
	done < "$MODULES_LIST"
	kmsg "TB330FU MOD: done loaded=$loaded_mods failed=$failed_mods"
	return 0
}

load_kpoc_modules() {
	[ -r "$KPOC_MODULES_LIST" ] || {
		kmsg "KPOC module list missing: $KPOC_MODULES_LIST"
		return 1
	}
	while IFS= read -r module || [ -n "$module" ]; do
		case "$module" in
			''|'#'*) continue ;;
		esac
		module="${module#/lib/modules/}"
		if [ ! -f "$MODULE_DIR/$module" ]; then
			kmsg "KPOC module missing: $module"
			return 1
		fi
	done < "$KPOC_MODULES_LIST"

	kmsg "loading KPOC charging/key modules from $KPOC_MODULES_LIST"
	while IFS= read -r module || [ -n "$module" ]; do
		case "$module" in
			''|'#'*) continue ;;
		esac
		module="${module#/lib/modules/}"
		if [ "$module" = "mm8013.ko" ]; then
			provider_wait=0
			while [ ! -e "$SYSFS_ROOT/class/power_supply/mtk-master-charger" ] && [ "$provider_wait" -lt 5 ]; do
				bb sleep 1
				provider_wait=$((provider_wait + 1))
			done
			if [ ! -e "$SYSFS_ROOT/class/power_supply/mtk-master-charger" ]; then
				kmsg "KPOC master charger provider did not register within 5s"
				return 1
			fi
			kmsg "KPOC master charger provider ready before mm8013"
		fi
		if module_loaded "$module" || bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg" || module_loaded "$module"; then
			kmsg "KPOC module ready: $module"
		else
			kmsg "KPOC module failed: $module"
			return 1
		fi
	done < "$KPOC_MODULES_LIST"
	return 0
}

find_expdb_devt() {
	for _fe_dir in "$SYSFS_ROOT"/class/block/mmcblk0p*; do
		[ -r "$_fe_dir/dev" ] || continue
		_fe_name=""
		if [ -r "$_fe_dir/uevent" ]; then
			while IFS= read -r _fe_line || [ -n "$_fe_line" ]; do
				case "$_fe_line" in
					PARTNAME=*) _fe_name="${_fe_line#PARTNAME=}" ;;
				esac
			done < "$_fe_dir/uevent"
		fi
		if [ "$_fe_name" = "expdb" ]; then
			bb cat "$_fe_dir/dev" 2>/dev/null || true
			return 0
		fi
	done
	if [ -r "$SYSFS_ROOT/class/block/mmcblk0p6/size" ] && [ -r "$SYSFS_ROOT/class/block/mmcblk0p6/dev" ]; then
		if [ "$(bb cat "$SYSFS_ROOT/class/block/mmcblk0p6/size" 2>/dev/null)" = "40960" ]; then
			bb cat "$SYSFS_ROOT/class/block/mmcblk0p6/dev" 2>/dev/null || true
			return 0
		fi
	fi
	return 1
}

load_blklog() {
	[ -f "$MODULE_DIR/tb330fu_blklog.ko" ] || return 0
	[ -d "$SYSFS_ROOT/bus/platform/devices/$INTERNAL_MMC_CONTROLLER" ] || return 0
	module_loaded "tb330fu_blklog.ko" && return 0
	_bl_try=0
	_bl_devt=""
	while [ "$_bl_try" -lt 10 ]; do
		_bl_devt="$(find_expdb_devt || true)"
		[ -n "$_bl_devt" ] && break
		_bl_try=$((_bl_try + 1))
		bb sleep 1
	done
	if [ -z "$_bl_devt" ]; then
		kmsg "tb330fu_blklog: expdb block device not found"
		return 0
	fi
	if bb insmod "$MODULE_DIR/tb330fu_blklog.ko" devt="$_bl_devt" 2>"$DEV_ROOT/kmsg"; then
		kmsg "tb330fu_blklog active on $_bl_devt"
	else
		kmsg "WARNING: tb330fu_blklog failed on $_bl_devt"
	fi
	return 0
}

setup_early_usb_ncm() {
	return 0
}

populate_block_nodes() {
	for dev_file in "$SYSFS_ROOT"/class/block/*/dev; do
		[ -r "$dev_file" ] || continue
		bname="$(bb basename "$(bb dirname "$dev_file")")"
		maj_min="$(bb cat "$dev_file" 2>/dev/null)"
		maj="${maj_min%:*}"
		min="${maj_min#*:}"
		if [ -n "$maj" ] && [ -n "$min" ] && [ ! -b "$DEV_ROOT/$bname" ]; then
			bb mknod "$DEV_ROOT/$bname" b "$maj" "$min" 2>/dev/null || true
		fi
	done
}

find_sysfs_block_node() {
	target_name="$1"
	count=0
	while [ "$count" -lt "$MMC_DISCOVERY_TIMEOUT" ]; do
		populate_block_nodes
		if [ -b "$DEV_ROOT/$target_name" ]; then
			echo "$DEV_ROOT/$target_name"
			return 0
		fi
		count=$((count + 1))
		bb sleep 1
	done
	return 1
}

find_by_blkid_tag() {
	spec="$1"
	count=0
	while [ "$count" -lt "$MMC_DISCOVERY_TIMEOUT" ]; do
		populate_block_nodes
		for devnode in "$DEV_ROOT"/vd* "$DEV_ROOT"/mmcblk* "$DEV_ROOT"/sd*; do
			[ -b "$devnode" ] || continue
			info="$(bb blkid "$devnode" 2>/dev/null || true)"
			case "$info" in
				*"$spec"*)
					echo "$devnode"
					return 0
					;;
			esac
		done
		count=$((count + 1))
		bb sleep 1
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

recovery_mode() {
	ERR_CODE="$1"
	reason="$2"
	kmsg "RECOVERY MODE: err=$ERR_CODE stage=$LAST_STAGE reason=$reason"
	log_boot "RECOVERY_STATUS=FAILED"
	log_boot "ERR_CODE=$ERR_CODE"
	log_boot "REASON=$reason"
	con ""
	con "========================================"
	con "TB330FU-Linux — Emergency Recovery"
	con "========================================"
	con "BOOT FAILED [$ERR_CODE]"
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
	con "  [ $DIAG_INIT ] /sbin/init & runtime validated"
	con ""
	con "Detected block devices:"
	bb cat /proc/partitions 2>/dev/null | while IFS= read -r pl; do con "  $pl"; done
	con ""

	if [ "$(cmdline_param tb330fu.test_noninteractive || true)" = "1" ]; then
		con "Non-interactive test mode: halting cleanly."
		while :; do bb sleep 60; done
	fi

	while :; do
		con "Available actions:"
		con "  1. Open emergency shell"
		con "  2. Display storage devices & blkid"
		con "  3. Inspect filesystem metadata & mounts"
		con "  4. View kernel logs (last 30 lines)"
		con "  5. Inspect boot configuration & stage1 log"
		con "  6. Rescan storage devices & retry boot"
		con "  7. Reboot"
		con "  8. Power off"
		printf "Select [1-8]: " > "$DEV_ROOT/console" 2>/dev/null || printf "Select [1-8]: "
		if ! read -r choice < "$DEV_ROOT/console" 2>/dev/null; then
			kmsg "recovery_mode: console input unavailable (EOF); holding PID 1 alive"
			while :; do bb sleep 10; done
		fi
		case "$choice" in
			1)
				con "Starting BusyBox emergency shell (type 'exit' to return to menu)..."
				/bin/busybox setsid /bin/busybox cttyhack /bin/busybox sh < "$DEV_ROOT/console" > "$DEV_ROOT/console" 2>&1 || true
				;;
			2)
				populate_block_nodes
				bb cat /proc/partitions > "$DEV_ROOT/console" 2>&1 || true
				bb blkid > "$DEV_ROOT/console" 2>&1 || true
				;;
			3)
				bb mount > "$DEV_ROOT/console" 2>&1 || true
				bb df -h > "$DEV_ROOT/console" 2>&1 || true
				;;
			4)
				bb dmesg | bb tail -n 30 > "$DEV_ROOT/console" 2>&1 || true
				;;
			5)
				con "--- /proc/cmdline ---"
				bb cat /proc/cmdline > "$DEV_ROOT/console" 2>&1 || true
				con "--- stage1 boot log ---"
				bb cat "$BOOT_LOG" > "$DEV_ROOT/console" 2>&1 || true
				;;
			6)
				con "Rescanning storage and retrying root discovery..."
				return 1
				;;
			7)
				con "Rebooting..."
				bb reboot -f
				;;
			8)
				con "Powering off..."
				bb poweroff -f
				;;
			*)
				con "Invalid selection."
				;;
		esac
	done
}

validate_and_mount_root() {
	blk_dev="$1"
	[ -b "$blk_dev" ] || { ERR_CODE="ERR_ROOT_NOT_FOUND"; kmsg "not a block device: $blk_dev"; return 1; }
	DIAG_ROOTFS="OK"
	set_stage "06_ROOT_DETECTED"

	fs_info="$(bb blkid "$blk_dev" 2>/dev/null || true)"
	case "$fs_info" in
		*TYPE=\"ext4\"*) ;;
		*)
			ERR_CODE="ERR_UNSUPPORTED_FS"
			kmsg "unsupported or non-ext4 filesystem on $blk_dev: ${fs_info:-unknown}"
			return 1
			;;
	esac

	# Pre-mount ext4 check and automatic expansion (e.g., 2.5 GiB image on 45 GiB userdata)
	if [ -x /sbin/e2fsck ] && [ -x /sbin/resize2fs ]; then
		kmsg "checking and expanding ext4 on $blk_dev if needed..."
		e2_out="$(/sbin/e2fsck -f -p "$blk_dev" 2>&1 || true)"
		[ -n "$e2_out" ] && kmsg "e2fsck: $e2_out"
		if r2_out="$(/sbin/resize2fs "$blk_dev" 2>&1)"; then
			kmsg "ext4 resize check complete on $blk_dev: $r2_out"
		else
			kmsg "WARNING: resize2fs failed on $blk_dev: $r2_out"
		fi
	fi

	if ! bb mount -t ext4 -o rw,noatime "$blk_dev" /newroot 2>"$DEV_ROOT/kmsg"; then
		if [ -n "$fs_info" ]; then
			ERR_CODE="ERR_MOUNT_FAILED"
		else
			ERR_CODE="ERR_CORRUPT_FS"
		fi
		return 1
	fi
	DIAG_MOUNT="OK"
	set_stage "07_ROOT_MOUNTED"

	for d in etc bin proc sys dev; do
		[ -d "/newroot/$d" ] || {
			ERR_CODE="ERR_INVALID_ROOT_META"
			kmsg "missing essential directory /$d on $blk_dev"
			bb umount /newroot 2>/dev/null || true
			return 1
		}
	done

	init_bin="/newroot/sbin/init"
	if [ ! -x "$init_bin" ]; then
		init_target="$(bb readlink "$init_bin" 2>/dev/null || true)"
		case "$init_target" in
			/*)
				if [ ! -x "/newroot$init_target" ]; then
					ERR_CODE="ERR_MISSING_INIT"
					kmsg "missing executable /sbin/init ($init_target) on $blk_dev"
					bb umount /newroot 2>/dev/null || true
					return 1
				fi
				init_bin="/newroot$init_target"
				;;
			*)
				ERR_CODE="ERR_MISSING_INIT"
				kmsg "missing executable /sbin/init on $blk_dev"
				bb umount /newroot 2>/dev/null || true
				return 1
				;;
		esac
	fi

	# Check ELF dynamic linker if /sbin/init is dynamically linked (Arch systemd)
	if bb grep -q "/lib/ld-linux-aarch64.so.1" "$init_bin" 2>/dev/null; then
		if [ ! -e /newroot/lib/ld-linux-aarch64.so.1 ] && [ ! -e /newroot/usr/lib/ld-linux-aarch64.so.1 ]; then
			ERR_CODE="ERR_MISSING_SHLIB"
			kmsg "missing dynamic linker ld-linux-aarch64.so.1 for $init_bin"
			bb umount /newroot 2>/dev/null || true
			return 1
		fi
	fi

	DIAG_INIT="OK"
	set_stage "08_ROOT_VALIDATED"
	return 0
}

attempt_boot() {
	root_override="$(cmdline_param root || true)"
	# Stock MT6768 DTB chosen/bootargs sets root=/dev/ram for Android init; treat as auto-discovery.
	if [ "$root_override" = "/dev/ram" ]; then
		root_override=""
	fi
	root_dev=""
	log_boot "ROOT_SPEC=${root_override:-auto}"

	if [ -n "$root_override" ]; then
		case "$root_override" in
			UUID=*|PARTUUID=*|LABEL=*)
				key="${root_override%%=*}"
				val="${root_override#*=}"
				if blk="$(find_by_blkid_tag "${key}=\"${val}\"")"; then
					DIAG_STORAGE="OK"
					set_stage "05_STORAGE_DISCOVERY"
					root_dev="$blk"
				else
					recovery_mode "ERR_ROOT_NOT_FOUND" "Root specification '$root_override' not found" || return 1
				fi
				;;
			*)
				blk_name="${root_override#/dev/}"
				if blk="$(find_sysfs_block_node "$blk_name")"; then
					DIAG_STORAGE="OK"
					set_stage "05_STORAGE_DISCOVERY"
					root_dev="$blk"
				else
					populate_block_nodes
					if [ -z "$(bb ls "$DEV_ROOT"/vd* "$DEV_ROOT"/mmcblk* "$DEV_ROOT"/sd* 2>/dev/null || true)" ]; then
						recovery_mode "ERR_NO_STORAGE" "No block storage devices detected (looking for $root_override)" || return 1
					else
						recovery_mode "ERR_ROOT_NOT_FOUND" "Configured root device '$root_override' not found" || return 1
					fi
				fi
				;;
		esac
	else
		if blk="$(find_controller_part_node "$INTERNAL_MMC_CONTROLLER" "$INTERNAL_ROOT_PART")"; then
			DIAG_STORAGE="OK"
			set_stage "05_STORAGE_DISCOVERY"
			root_dev="$blk"
		elif blk="$(find_controller_part_node "$SD_MMC_CONTROLLER" "$SD_ROOT_PART")"; then
			DIAG_STORAGE="OK"
			set_stage "05_STORAGE_DISCOVERY"
			root_dev="$blk"
		else
			report_mmc_state
			recovery_mode "ERR_NO_STORAGE" "No internal eMMC or SD storage controller/partition found" || return 1
		fi
	fi

	log_boot "ROOT_DEV=$root_dev"
	if ! validate_and_mount_root "$root_dev"; then
		recovery_mode "${ERR_CODE:-ERR_MOUNT_FAILED}" "Root filesystem mount or validation failed on $root_dev" || return 1
	fi

	set_stage "09_SWITCH_ROOT"
	log_boot "RECOVERY_STATUS=NONE"
	if [ -d /newroot/run ] || bb mkdir -p /newroot/run 2>/dev/null; then
		bb mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /newroot/run 2>/dev/null || true
		bb cp "$BOOT_LOG" /newroot/run/tb330fu-boot.log 2>/dev/null || true
		# Stage verified late Type-C / OTG role-switch modules into /run so musb-hdrc
		# transitions from usb_on:0 to device gadget mode after systemd + usb-ncm start.
		if [ -f "$MODULE_DIR/extcon-mtk-usb.ko" ] && [ -d /newroot/etc/systemd/system ]; then
			bb mkdir -p /newroot/run/tb330fu-otg/mods /newroot/run/systemd/system/multi-user.target.wants 2>/dev/null || true
			for _om in tb330fu_intpol.ko pd_dbg_info.ko tcpc_class.ko adapter_class.ko charger_class.ko mtk_charger_algorithm_class.ko mtk_charger_framework.ko mm8013.ko mt635x-auxadc.ko i2c-mt65xx.ko tcpc_cps8851.ko aw35615_whole.ko sc8989x_charger.ko rt_pd_manager.ko extcon-mtk-usb.ko tcpci_late_sync.ko; do
				[ -f "$MODULE_DIR/$_om" ] && bb cp "$MODULE_DIR/$_om" /newroot/run/tb330fu-otg/mods/ 2>/dev/null || true
			done
			bb cat > /newroot/run/tb330fu-otg/otg.sh <<'TB330FU_OTG_SH'
#!/bin/sh
K() { printf '<6>TB330FU OTG: %s\n' "$*" > /dev/kmsg 2>/dev/null || true; }
D=/run/tb330fu-otg/mods
if [ -f "$D/tb330fu_intpol.ko" ]; then
	insmod "$D/tb330fu_intpol.ko" apply=1 dump=1 2>/dev/kmsg && K "loaded tb330fu_intpol.ko" || K "WARN: tb330fu_intpol failed"
fi
# Load the charger provider before MM8013; extcon-mtk-usb must precede tcpci_late_sync's TCPC attach IRQ.
for m in pd_dbg_info.ko tcpc_class.ko adapter_class.ko charger_class.ko mtk_charger_algorithm_class.ko mtk_charger_framework.ko mm8013.ko mt635x-auxadc.ko i2c-mt65xx.ko tcpc_cps8851.ko aw35615_whole.ko sc8989x_charger.ko rt_pd_manager.ko extcon-mtk-usb.ko tcpci_late_sync.ko; do
	if [ "$m" = "mm8013.ko" ]; then
		provider_wait=0
		while [ ! -e /sys/class/power_supply/mtk-master-charger ] && [ "$provider_wait" -lt 5 ]; do
			sleep 1
			provider_wait=$((provider_wait + 1))
		done
		if [ ! -e /sys/class/power_supply/mtk-master-charger ]; then
			K "ERROR: mtk-master-charger did not register within 5s; skipping mm8013.ko"
			continue
		fi
		K "confirmed mtk-master-charger provider; loading mm8013.ko"
	fi
	[ -f "$D/$m" ] || continue
	insmod "$D/$m" 2>/dev/kmsg && K "loaded $m" || K "WARN: $m failed"
done
for r in /sys/class/usb_role/*; do
	[ -w "$r/role" ] || continue
	cur="$(cat "$r/role" 2>/dev/null || true)"
	K "usb_role $(basename "$r")=$cur"
	if [ "$cur" = "none" ]; then
		echo device > "$r/role" 2>/dev/null || true
	fi
done
TB330FU_OTG_SH
			bb chmod 0755 /newroot/run/tb330fu-otg/otg.sh
			bb cat > /newroot/run/systemd/system/tb330fu-otg.service <<'TB330FU_OTG_UNIT'
[Unit]
Description=TB330FU Type-C / OTG USB role-switch bring-up
After=systemd-networkd.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh /run/tb330fu-otg/otg.sh

[Install]
WantedBy=multi-user.target
TB330FU_OTG_UNIT
			bb ln -sf ../tb330fu-otg.service /newroot/run/systemd/system/multi-user.target.wants/tb330fu-otg.service
			kmsg "TB330FU STAGE1: staged /run/systemd/system/tb330fu-otg.service"
		fi
	fi
	# Prevent systemd-modules-load / systemd-udevd from auto-probing all 326 unported
	# Android vendor modules (mediatek-drm, gz_main, vcodec, mali, etc.) until Milestone D.
	if [ -d /newroot/etc/modules-load.d ]; then
		bb mount -t tmpfs -o mode=0755,ro tmpfs /newroot/etc/modules-load.d 2>/dev/null || true
		kmsg "TB330FU STAGE1: masked /etc/modules-load.d for safe Milestone C boot"
	fi
	for _vdir in /newroot/usr/lib/modules/*/vendor /newroot/lib/modules/*/vendor; do
		if [ -d "$_vdir" ]; then
			bb mount -t tmpfs -o mode=0755,ro tmpfs "$_vdir" 2>/dev/null || true
			kmsg "TB330FU STAGE1: masked $_vdir for safe Milestone C boot"
			break
		fi
	done
	con "[ OK ] Initramfs started"
	con "[ OK ] Root filesystem mounted ($root_dev)"
	con "[ OK ] Switching to /sbin/init"

	if [ -r "$SYSFS_ROOT/class/tty/tb330fb0/dev" ]; then
		IFS=: read -r _tb_maj _tb_min < "$SYSFS_ROOT/class/tty/tb330fb0/dev"
		if [ -n "$_tb_maj" ] && [ -n "$_tb_min" ]; then
			[ -c "$DEV_ROOT/tb330fb0" ] || bb mknod "$DEV_ROOT/tb330fb0" c "$_tb_maj" "$_tb_min" 2>/dev/null || true
			bb rm -f "$DEV_ROOT/console"
			bb mknod "$DEV_ROOT/console" c "$_tb_maj" "$_tb_min" 2>/dev/null && \
				kmsg "TB330FU DISP: /dev/console -> $_tb_maj:$_tb_min (tb330fb0)" || \
				kmsg "WARNING: failed to set /dev/console -> $_tb_maj:$_tb_min"
		fi
	fi

	bb mount --move "$DEV_ROOT" /newroot/dev || { recovery_mode "ERR_SWITCH_ROOT_FAILED" "Failed to move /dev" || return 1; }
	bb mount --move "$SYSFS_ROOT" /newroot/sys || { recovery_mode "ERR_SWITCH_ROOT_FAILED" "Failed to move /sys" || return 1; }
	bb mount --move /proc /newroot/proc || { recovery_mode "ERR_SWITCH_ROOT_FAILED" "Failed to move /proc" || return 1; }

	exec /bin/busybox switch_root /newroot /sbin/init
	recovery_mode "ERR_SWITCH_ROOT_FAILED" "switch_root to /sbin/init failed" || return 1
}

main() {
	mount_early || recovery_mode "ERR_EARLY_MOUNT" "Early filesystem mount (/proc,/sys,/dev) failed"
	DIAG_INITRAMFS="OK"
	set_stage "02_INITRAMFS_STARTED"
	set_stage "03_EARLY_INIT"

	if [ -x "$KPOC_INIT" ] && "$KPOC_INIT" --check; then
		kmsg "validated charger boot: bootreason=usb, atag bootmode=8/type=1"
		if load_early_modules && load_kpoc_modules; then
			set_stage "04_KPOC_CHARGING"
			"$KPOC_INIT"
			kpoc_status=$?
			kmsg "KPOC PID 1 exited with status $kpoc_status; continuing normal boot"
		else
			kmsg "KPOC charging stack setup failed; continuing normal boot"
		fi
	fi

	load_display_modules
	load_early_modules || recovery_mode "ERR_MODULE_LOAD" "Early kernel module loading failed"
	report_mmc_state
	load_blklog
	setup_early_usb_ncm
	set_stage "04_HARDWARE_DISCOVERY"

	if [ "$(cmdline_param tb330fu.diag_hold || true)" = "1" ]; then
		kmsg "tb330fu.diag_hold=1 requested; populating block nodes and holding PID 1 alive"
		bb sleep 2
		populate_block_nodes
		bb dmesg > /dev/.tb330fu-dmesg-stage1.log 2>/dev/null || true
		while :; do bb sleep 10; done
	fi

	while :; do
		attempt_boot || continue
		break
	done
}

main "$@"
