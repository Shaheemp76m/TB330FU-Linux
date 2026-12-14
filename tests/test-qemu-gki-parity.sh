#!/usr/bin/env bash
set -euo pipefail

# Host-only GKI-parity QEMU verification for TB330FU-Linux (no devtmpfs, no FHANDLE/USER_NS/PID_NS, SELinux compiled + lsm=bpf).
# Validates Arch Linux ARM (systemd) under stock boot-debug.img kernel constraints using rdinit=/tb330fu-init.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KCFG="$ROOT_DIR/build/qemu-gki-kernel/.config"
KIMG="$ROOT_DIR/build/qemu-gki-kernel/arch/arm64/boot/Image"
INITRD="${1:-$ROOT_DIR/build/boot/stage1.cpio}"
SRC_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
TEST_DIR="$ROOT_DIR/build/tests/gki-parity"
TEST_IMG="$TEST_DIR/archarm-gki-test.ext4"
LOG_FILE="$TEST_DIR/gki-parity-systemd.log"

for cmd in qemu-system-aarch64 python3 cp grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-qemu-kernel.sh --gki-parity)" >&2; exit 1; }
[ -f "$KCFG" ] || { echo "ERROR: missing $KCFG" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD" >&2; exit 1; }
[ -f "$SRC_IMG" ] || { echo "ERROR: missing $SRC_IMG" >&2; exit 1; }

echo "=== Verifying GKI-parity QEMU kernel config ==="
! grep -qE '^CONFIG_(DEVTMPFS|DEVTMPFS_MOUNT|IPC_NS)=y' "$KCFG" || { echo "ERROR: DEVTMPFS/IPC_NS must be disabled in $KCFG" >&2; exit 1; }
for opt in CONFIG_DEVTMPFS CONFIG_FHANDLE CONFIG_USER_NS CONFIG_PID_NS CONFIG_POSIX_MQUEUE CONFIG_SYSVIPC CONFIG_TMPFS_POSIX_ACL CONFIG_TMPFS_XATTR CONFIG_AUTOFS_FS; do
  grep -qx "# $opt is not set" "$KCFG" || { echo "ERROR: expected '# $opt is not set' in $KCFG" >&2; exit 1; }
done
grep -qx "CONFIG_SECURITY_SELINUX=y" "$KCFG" || { echo "ERROR: expected CONFIG_SECURITY_SELINUX=y in $KCFG" >&2; exit 1; }
echo "  [PASS] QEMU GKI-parity kernel matches stock boot-debug.img constraints (no devtmpfs)"

mkdir -p "$TEST_DIR"
cp --sparse=always "$SRC_IMG" "$TEST_IMG"

echo "=== Booting Arch Linux ARM under GKI-parity kernel (rdinit=/tb330fu-init lsm=bpf) ==="
python3 - "$KIMG" "$INITRD" "$TEST_IMG" "$LOG_FILE" <<'PY'
import os
import pty
import select
import subprocess
import sys
import time

kimg, initrd, img, log_path = sys.argv[1:5]
cmd = [
    "qemu-system-aarch64",
    "-M", "virt",
    "-cpu", "cortex-a53",
    "-m", "1G",
    "-nographic",
    "-no-reboot",
    "-kernel", kimg,
    "-initrd", initrd,
    "-drive", f"file={img},if=none,format=raw,id=hd0",
    "-device", "virtio-blk-device,drive=hd0",
    "-netdev", "user,id=net0",
    "-device", "virtio-net-device,netdev=net0",
    "-append", "console=ttyAMA0 rdinit=/tb330fu-init root=/dev/vda rw printk.devkmsg=on log_buf_len=2m ignore_loglevel systemd.mask=systemd-pstore.service lsm=bpf",
]

master_fd, slave_fd = pty.openpty()
proc = subprocess.Popen(cmd, stdin=slave_fd, stdout=slave_fd, stderr=slave_fd, close_fds=True)
os.close(slave_fd)
buf = bytearray()

def read_until(patterns, timeout_s):
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        r, _, _ = select.select([master_fd], [], [], 0.5)
        if master_fd in r:
            try:
                chunk = os.read(master_fd, 4096)
            except OSError:
                break
            if not chunk:
                break
            buf.extend(chunk)
            text = buf.decode("utf-8", errors="replace")
            for p in patterns:
                if p in text:
                    return p
        if proc.poll() is not None:
            break
    return None

def send_line(s):
    os.write(master_fd, (s + "\r").encode("utf-8"))

try:
    if read_until(["tb330fu login:"], 700) != "tb330fu login:":
        raise RuntimeError("Timed out waiting for 'tb330fu login:'")
    time.sleep(0.5)
    send_line("tb330fu")
    if read_until(["Password:"], 45) != "Password:":
        raise RuntimeError("Timed out waiting for Password prompt")
    time.sleep(0.5)
    send_line("tb330fu")
    if read_until(["tb330fu@tb330fu", "$ "], 240) is None:
        raise RuntimeError("Timed out waiting for interactive bash prompt")

    cmds = [
        "test -c /dev/null && echo DEV_NULL_CHAR_OK",
        "awk '$2==\"/dev\" {print \"DEV_FSTYPE=\" $3}' /proc/mounts",
        "ps -p 1 -o pid=,comm=",
        "systemctl is-system-running --wait || true",
        "systemctl --failed --no-pager || true",
        "systemctl is-active systemd-journald systemd-udevd systemd-logind systemd-networkd sshd tb330fu-devd || true",
        "cat /proc/cmdline",
        "cat /run/tb330fu-boot.log",
        'echo "GKI_PARITY_VERIFY_""DONE"',
    ]
    for c in cmds:
        send_line(c)
        time.sleep(2.5)
    if read_until(["GKI_PARITY_VERIFY_DONE"], 420) != "GKI_PARITY_VERIFY_DONE":
        raise RuntimeError("Timed out waiting for GKI_PARITY_VERIFY_DONE")
    proc.terminate()
    proc.wait(timeout=15)
finally:
    with open(log_path, "wb") as f:
        f.write(bytes(buf))
    try:
        os.close(master_fd)
    except OSError:
        pass
    if proc.poll() is None:
        proc.kill()
        proc.wait()
PY

echo "=== Checking GKI-parity QEMU boot log ==="
grep -qF "DEV_NULL_CHAR_OK" "$LOG_FILE" || { echo "FAIL: /dev/null not char device"; tail -n 60 "$LOG_FILE"; exit 1; }
grep -qF "DEV_FSTYPE=tmpfs" "$LOG_FILE" || { echo "FAIL: /dev is not tmpfs"; tail -n 60 "$LOG_FILE"; exit 1; }
grep -qE '1[[:space:]]+systemd' "$LOG_FILE" || { echo "FAIL: PID 1 not systemd"; tail -n 60 "$LOG_FILE"; exit 1; }
grep -qF "RECOVERY_STATUS=NONE" "$LOG_FILE" || { echo "FAIL: stage1 boot log missing"; tail -n 60 "$LOG_FILE"; exit 1; }
echo "  [PASS] /dev/null is char device, /dev is tmpfs (no devtmpfs), systemd is PID 1, stage1 handoff OK"
echo "=== Systemd status & failed units summary ==="
grep -E '^(DEV_NULL|DEV_FSTYPE|LOAD|UNIT|●|  ●|active|inactive|failed|degraded|running|systemd-|tb330fu-)' "$LOG_FILE" | tail -n 45 || true
echo "QEMU_GKI_PARITY_BOOT: VERIFIED"
