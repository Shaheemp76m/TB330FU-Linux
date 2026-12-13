#!/usr/bin/env bash
set -euo pipefail

# Build a minimal ARM64 QEMU 'virt' 6.6.118 test kernel (build/qemu-kernel/Image)
# for host-only stage1 + rootfs + failure-injection testing.
# NOTE: QEMU 'virt' kernel is NOT for physical TB330FU hardware.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="$ROOT_DIR/upstream/kernel-common"
KOUT="$ROOT_DIR/build/qemu-kernel"
CLANG_BIN="$ROOT_DIR/toolchains/clang-r510928/bin"

[ -x "$CLANG_BIN/clang" ] || { echo "ERROR: missing clang" >&2; exit 1; }
[ -f "$KSRC/Makefile" ] || { echo "ERROR: missing $KSRC" >&2; exit 1; }

mkdir -p "$KOUT"
cat > "$KOUT/qemu-virt.fragment" <<'CFG'
CONFIG_64BIT=y
CONFIG_SMP=y
CONFIG_NR_CPUS=2
CONFIG_PRINTK=y
CONFIG_EARLY_PRINTK=y
CONFIG_BLK_DEV_INITRD=y
CONFIG_RD_GZIP=y
CONFIG_RD_LZ4=y
CONFIG_BINFMT_ELF=y
CONFIG_BINFMT_SCRIPT=y
CONFIG_TTY=y
CONFIG_SERIAL_AMBA_PL011=y
CONFIG_SERIAL_AMBA_PL011_CONSOLE=y
CONFIG_DEVTMPFS=y
CONFIG_DEVTMPFS_MOUNT=y
CONFIG_PROC_FS=y
CONFIG_SYSFS=y
CONFIG_TMPFS=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_TMPFS_XATTR=y
CONFIG_FHANDLE=y
CONFIG_EPOLL=y
CONFIG_SIGNALFD=y
CONFIG_TIMERFD=y
CONFIG_EVENTFD=y
CONFIG_SHMEM=y
CONFIG_INOTIFY_USER=y
CONFIG_FANOTIFY=y
CONFIG_AUTOFS_FS=y
CONFIG_CGROUPS=y
CONFIG_CGROUP_FREEZER=y
CONFIG_CGROUP_PIDS=y
CONFIG_MEMCG=y
CONFIG_NAMESPACES=y
CONFIG_UTS_NS=y
CONFIG_IPC_NS=y
CONFIG_PID_NS=y
CONFIG_NET_NS=y
CONFIG_USER_NS=y
CONFIG_SECCOMP=y
CONFIG_PCI=y
CONFIG_VIRTIO_MENU=y
CONFIG_VIRTIO_PCI=y
CONFIG_VIRTIO_MMIO=y
CONFIG_BLK_DEV=y
CONFIG_VIRTIO_BLK=y
CONFIG_EXT4_FS=y
CONFIG_EXT4_FS_POSIX_ACL=y
CONFIG_EXT4_FS_SECURITY=y
CONFIG_NET=y
CONFIG_PACKET=y
CONFIG_UNIX=y
CONFIG_INET=y
CONFIG_NETLINK_DIAG=y
CONFIG_SYSVIPC=y
CONFIG_POSIX_MQUEUE=y
CONFIG_PSI=y
CONFIG_NETDEVICES=y
CONFIG_VIRTIO_NET=y
CFG

export PATH="$CLANG_BIN:$PATH"
export ARCH=arm64
export LLVM=1
export LLVM_IAS=1
export LOCALVERSION=""

if [ ! -f "$KOUT/.config" ]; then
  make -C "$KSRC" O="$KOUT" allnoconfig
fi
"$KSRC/scripts/kconfig/merge_config.sh" -m -O "$KOUT" "$KOUT/.config" "$KOUT/qemu-virt.fragment"
make -C "$KSRC" O="$KOUT" olddefconfig
make -C "$KSRC" O="$KOUT" -j2 Image

file "$KOUT/arch/arm64/boot/Image"
ls -lh "$KOUT/arch/arm64/boot/Image"
