#!/usr/bin/env bash
set -euo pipefail

# Host-only QEMU full-system verification suite for Arch Linux ARM (aarch64) + systemd PID 1.
# Tests on a disposable copy of build/archarm-rootfs.ext4 under build/tests/ (zero tablet impact).
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
SRC_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
TEST_DIR="$ROOT_DIR/build/tests"
TEST_IMG="$TEST_DIR/archarm-test.ext4"
LOG_FILE="$TEST_DIR/archarm-systemd.log"

for cmd in qemu-system-aarch64 python3 cp grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-qemu-kernel.sh)" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD (run scripts/pack-stage1-ramdisk.sh)" >&2; exit 1; }
[ -f "$SRC_IMG" ] || { echo "ERROR: missing $SRC_IMG (run scripts/build-archarm-rootfs.sh)" >&2; exit 1; }

mkdir -p "$TEST_DIR"
cp --sparse=always "$SRC_IMG" "$TEST_IMG"

echo "=== Booting Arch Linux ARM (systemd PID 1) in QEMU virt ==="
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
    "-netdev", "user,id=net0,hostfwd=tcp:127.0.0.1:22222-:22",
    "-device", "virtio-net-device,netdev=net0",
    "-append", "console=ttyAMA0 root=/dev/vda rw",
]

master_fd, slave_fd = pty.openpty()
proc = subprocess.Popen(
    cmd,
    stdin=slave_fd,
    stdout=slave_fd,
    stderr=slave_fd,
    close_fds=True,
)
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
    hit = read_until(["tb330fu login:"], 700)
    if hit != "tb330fu login:":
        raise RuntimeError("Timed out waiting for 'tb330fu login:'")

    time.sleep(0.5)
    send_line("tb330fu")
    if read_until(["Password:"], 45) != "Password:":
        raise RuntimeError("Timed out waiting for Password prompt")

    time.sleep(0.5)
    send_line("tb330fu")
    if read_until(["tb330fu@tb330fu", "$ "], 240) is None:
        raise RuntimeError("Timed out waiting for interactive bash prompt")

    marker = "ARCH_SYSTEMD_VERIFY_DONE"
    cmds = [
        "cat /etc/os-release",
        "ps -p 1 -o pid=,comm=",
        "systemctl is-system-running --wait || true",
        "systemctl status --no-pager -n 0 || true",
        "systemctl is-active systemd-journald systemd-udevd systemd-logind systemd-networkd sshd tb330fu-devd || true",
        "echo tb330fu | sudo -S id",
        "pacman -Q systemd pacman bash openssh",
        "grep '^IgnorePkg' /etc/pacman.conf",
        "ip -brief addr show",
        "tb330fu-hwtest --json",
        "sudo tb330fu-update status",
        "ls /lib/modules/6.6.118-android15-8-g0393b5aebcd1-4k/vendor/*.ko | wc -l",
        "test -f /lib/firmware/WIFI_RAM_CODE_soc1_0_1a_1.bin && echo FW_BLOB_OK",
        "cat /run/tb330fu-boot.log",
        'echo "ARCH_SYSTEMD_""VERIFY_DONE"',
    ]
    for c in cmds:
        send_line(c)
        time.sleep(2.5)

    if read_until([marker], 420) != marker:
        raise RuntimeError("Timed out waiting for verification commands output")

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

echo "=== Verifying Arch Linux ARM + systemd boot log ==="
assert_grep() {
  local pattern="$1"
  local label="$2"
  if grep -qE "$pattern" "$LOG_FILE"; then
    echo "  [PASS] $label"
  else
    echo "  [FAIL] $label (missing regex: $pattern)"
    tail -n 60 "$LOG_FILE"
    exit 1
  fi
}

assert_grep 'ID=tb330fu-linux' "/etc/os-release has TB330FU-Linux identity"
assert_grep '1[[:space:]]+systemd' "PID 1 is systemd"
assert_grep 'uid=0\(root\)' "Non-root user tb330fu sudo works"
assert_grep 'systemd [0-9]+' "pacman -Q reports installed systemd"
assert_grep 'IgnorePkg = linux-aarch64' "pacman IgnorePkg protects custom kernel"
assert_grep '"subsystems":' "tb330fu-hwtest --json executed cleanly"
assert_grep 'No updates applied yet' "tb330fu-update status executed cleanly"
assert_grep '346' "346 kernel modules (344 vendor + rfkill + libarc4) present"
assert_grep 'FW_BLOB_OK' "vendor firmware blobs present in /lib/firmware"
assert_grep 'RECOVERY_STATUS=NONE' "/run/tb330fu-boot.log handoff present"
assert_grep 'ARCH_SYSTEMD_VERIFY_DONE' "Interactive bash commands executed cleanly"
echo "ARCH_ARM_SYSTEMD_QEMU_TEST: VERIFIED"
