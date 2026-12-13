#!/usr/bin/env bash
set -euo pipefail

# Stage 11H: First-boot & network-unavailable resilience test in QEMU (Arch ARM + systemd PID 1).
# Boots with -nic none so eth0/SSH are unavailable, proving local console login + sudo +
# stage1 /run/tb330fu-boot.log handoff still work cleanly.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
SRC_IMG="$ROOT_DIR/build/archarm-rootfs.ext4"
TEST_DIR="$ROOT_DIR/build/tests"
TEST_IMG="$TEST_DIR/firstboot-nonet.ext4"
LOG_FILE="$TEST_DIR/firstboot-nonet.log"

for cmd in qemu-system-aarch64 python3 cp grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] && [ -f "$INITRD" ] && [ -f "$SRC_IMG" ] || { echo "ERROR: missing kernel/initrd/archarm-rootfs.ext4" >&2; exit 1; }

mkdir -p "$TEST_DIR"
cp --sparse=always "$SRC_IMG" "$TEST_IMG"

echo "=== Booting Arch Linux ARM (systemd PID 1, -nic none) in QEMU ==="
python3 - "$KIMG" "$INITRD" "$TEST_IMG" "$LOG_FILE" <<'PY'
import os, pty, select, subprocess, sys, time
kimg, initrd, img, log_path = sys.argv[1:5]
cmd = [
    "qemu-system-aarch64", "-M", "virt", "-cpu", "cortex-a53", "-m", "1G",
    "-nographic", "-no-reboot", "-nic", "none",
    "-kernel", kimg, "-initrd", initrd,
    "-drive", f"file={img},if=none,format=raw,id=hd0",
    "-device", "virtio-blk-device,drive=hd0",
    "-append", "console=ttyAMA0 root=/dev/vda rw",
]
mfd, sfd = pty.openpty()
proc = subprocess.Popen(cmd, stdin=sfd, stdout=sfd, stderr=sfd, close_fds=True)
os.close(sfd)
buf = bytearray()
def read_until(pats, timeout_s):
    dl = time.monotonic() + timeout_s
    while time.monotonic() < dl:
        r, _, _ = select.select([mfd], [], [], 0.5)
        if mfd in r:
            try: chunk = os.read(mfd, 4096)
            except OSError: break
            if not chunk: break
            buf.extend(chunk)
            txt = buf.decode("utf-8", errors="replace")
            for p in pats:
                if p in txt: return p
        if proc.poll() is not None: break
    return None
def send_line(s): os.write(mfd, (s + "\r").encode("utf-8"))
try:
    if read_until(["tb330fu login:"], 700) != "tb330fu login:":
        raise RuntimeError("Timed out waiting for 'tb330fu login:'")
    time.sleep(0.5); send_line("tb330fu")
    if read_until(["Password:"], 45) != "Password:":
        raise RuntimeError("Timed out waiting for Password prompt")
    time.sleep(0.5); send_line("tb330fu")
    if read_until(["tb330fu@tb330fu", "$ "], 120) is None:
        raise RuntimeError("Timed out waiting for bash prompt")
    for c in [
        "cat /run/tb330fu-boot.log",
        "ps -p 1 -o pid=,comm=",
        "echo tb330fu | sudo -S id",
        'echo "FIRSTBOOT_NONET_""OK"',
    ]:
        send_line(c)
        time.sleep(2.0)
    if read_until(["FIRSTBOOT_NONET_OK"], 60) != "FIRSTBOOT_NONET_OK":
        raise RuntimeError("Timed out waiting for FIRSTBOOT_NONET_OK")
    proc.terminate()
    proc.wait(timeout=15)
finally:
    open(log_path, "wb").write(bytes(buf))
    try: os.close(mfd)
    except OSError: pass
    if proc.poll() is None: proc.kill(); proc.wait()
PY

grep -qF "RECOVERY_STATUS=NONE" "$LOG_FILE"
grep -qE "1[[:space:]]+systemd" "$LOG_FILE"
grep -qF "uid=0(root)" "$LOG_FILE"
grep -qF "FIRSTBOOT_NONET_OK" "$LOG_FILE"
echo "  [PASS] /run/tb330fu-boot.log handoff present"
echo "  [PASS] systemd PID 1 + local non-root login + sudo work with -nic none"
echo "TEST_FIRSTBOOT_SUITE: VERIFIED"
