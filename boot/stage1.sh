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
MODULES_LIST="${MODULES_LIST:-$MODULE_DIR/modules.load}"
SYSFS_ROOT="${SYSFS_ROOT:-/sys}"
DEV_ROOT="${DEV_ROOT:-/dev}"
MMC_DISCOVERY_TIMEOUT="${MMC_DISCOVERY_TIMEOUT:-10}"
INITRAMFS_VERSION="tb330fu-stage1-11.0"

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

load_early_modules() {
	if [ -f "$MODULE_DIR/tb330fu_intpol.ko" ]; then
		kmsg "loading tb330fu_intpol.ko (apply=1)"
		bb insmod "$MODULE_DIR/tb330fu_intpol.ko" apply=1 dump=1 2>"$DEV_ROOT/kmsg" || kmsg "WARNING: tb330fu_intpol failed"
	fi
	if [ -d "$MODULE_DIR" ] && [ "${USB_DIAG_ONLY:-1}" = "1" ] && [ -f "$MODULE_DIR/musb_hdrc.ko" ]; then
		kmsg "USB_DIAG_ONLY=1: loading verified 32-module clock/pinctrl/pmic/mmc/USB-NCM chain"
		loaded_mods=0
		failed_mods=0
		for module in \
			aee_aed.ko \
			clk-common.ko \
			clk-mt6768.ko \
			clk-mt6768-pg.ko \
			pinctrl-mtk-v2.ko \
			pinctrl-mt6768.ko \
			mtk-scpsys.ko \
			mtk-scpsys-mt6768.ko \
			mtk-pmic-wrap.ko \
			clkbuf.ko \
			mrdump.ko \
			pinctrl-mtk-common-v2_debug.ko \
			irq-dbg.ko \
			blocktag.ko \
			mtk-mmc-dbg.ko \
			ufs-mediatek-dbg.ko \
			rpmb.ko \
			ufs-mediatek-mod.ko \
			mcDrvModule.ko \
			rpmb-mtk.ko \
			cqhci.ko \
			mtk-mmc.ko \
			phy-mtk-tphy.ko \
			pd_dbg_info.ko \
			tcpc_class.ko \
			mm8013.ko \
			tcpc_cps8851.ko \
			extcon-mtk-usb.ko \
			tcpci_late_sync.ko \
			phy-generic.ko \
			musb_hdrc.ko \
			musb_main.ko
		do
			if [ ! -f "$MODULE_DIR/$module" ]; then
				kmsg "WARNING: missing USB module: $module"
				failed_mods=$((failed_mods + 1))
				continue
			fi
			if bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg" || module_loaded "$module"; then
				loaded_mods=$((loaded_mods + 1))
			else
				kmsg "WARNING: insmod failed for $module (continuing)"
				failed_mods=$((failed_mods + 1))
			fi
		done
		kmsg "USB-NCM chain done: loaded=$loaded_mods failed=$failed_mods"
		if [ -f "$MODULE_DIR/tb330fu_blklog.ko" ]; then
			for _i in 1 2 3 4 5; do
				[ -r "$SYSFS_ROOT/class/block/mmcblk0p6/dev" ] && break
				bb sleep 1
			done
			if [ -r "$SYSFS_ROOT/class/block/mmcblk0p6/dev" ]; then
				expdb_devt="$(bb cat "$SYSFS_ROOT/class/block/mmcblk0p6/dev" 2>/dev/null || true)"
				[ -n "$expdb_devt" ] && bb insmod "$MODULE_DIR/tb330fu_blklog.ko" devt="$expdb_devt" 2>"$DEV_ROOT/kmsg" && kmsg "tb330fu_blklog active on $expdb_devt"
			fi
		fi
		return 0
	fi
	[ -r "$MODULES_LIST" ] || { kmsg "no modules list at $MODULES_LIST"; return 0; }
	kmsg "loading early modules from $MODULES_LIST"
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
		if bb insmod "$MODULE_DIR/$module" 2>"$DEV_ROOT/kmsg" || module_loaded "$module"; then
			loaded_mods=$((loaded_mods + 1))
		else
			kmsg "WARNING: insmod failed for $module (continuing)"
			failed_mods=$((failed_mods + 1))
		fi
	done < "$MODULES_LIST"
	kmsg "early modules done: loaded=$loaded_mods failed=$failed_mods"
	return 0
}

setup_early_usb_ncm() {
	for role_file in "$SYSFS_ROOT"/class/usb_role/*/role; do
		[ -w "$role_file" ] || continue
		echo none > "$role_file" 2>/dev/null || true
		echo device > "$role_file" 2>/dev/null || true
	done
	udc="$(bb ls "$SYSFS_ROOT/class/udc" 2>/dev/null | bb head -n 1 || true)"
	if [ -z "$udc" ]; then
		kmsg "early USB-NCM: no UDC in $SYSFS_ROOT/class/udc"
		return 0
	fi
	bb mkdir -p "$SYSFS_ROOT/kernel/config" /tmp/diag 2>/dev/null || true
	bb mount -t configfs none "$SYSFS_ROOT/kernel/config" 2>/dev/null || true
	g="$SYSFS_ROOT/kernel/config/usb_gadget/tb330fu"
	if [ ! -d "$g" ]; then
		bb mkdir -p "$g" "$g/strings/0x409" "$g/configs/c.1/strings/0x409" "$g/functions/ncm.usb0" 2>/dev/null || true
		echo 0x1d6b > "$g/idVendor" 2>/dev/null || true
		echo 0x0104 > "$g/idProduct" 2>/dev/null || true
		echo "TB330FU-Linux" > "$g/strings/0x409/manufacturer" 2>/dev/null || true
		echo "TB330FU Stage1 Diag" > "$g/strings/0x409/product" 2>/dev/null || true
		echo "tb330fu-stage1" > "$g/strings/0x409/serialnumber" 2>/dev/null || true
		echo "NCM" > "$g/configs/c.1/strings/0x409/configuration" 2>/dev/null || true
		bb ln -s "$g/functions/ncm.usb0" "$g/configs/c.1/" 2>/dev/null || true
		echo "$udc" > "$g/UDC" 2>/dev/null || true
	fi
	bb ifconfig usb0 192.168.7.2 netmask 255.255.255.0 up 2>/dev/null || true
	bb ln -sf "$BOOT_LOG" /tmp/diag/boot.log 2>/dev/null || true
	bb dmesg > /tmp/diag/dmesg.txt 2>/dev/null || true
	bb httpd -p 8080 -h /tmp/diag 2>/dev/null || true
	kmsg "early USB-NCM bound to $udc (192.168.7.2:8080)"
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
		read -r choice < "$DEV_ROOT/console" 2>/dev/null || choice="1"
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
		*TYPE=*)
			ERR_CODE="ERR_UNSUPPORTED_FS"
			kmsg "unsupported filesystem on $blk_dev: $fs_info"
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
	fi
	con "[ OK ] Initramfs started"
	con "[ OK ] Root filesystem mounted ($root_dev)"
	con "[ OK ] Switching to /sbin/init"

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

	load_early_modules || recovery_mode "ERR_MODULE_LOAD" "Early kernel module loading failed"
	setup_early_usb_ncm
	set_stage "04_HARDWARE_DISCOVERY"

	while :; do
		attempt_boot || continue
		break
	done
}

main "$@"
