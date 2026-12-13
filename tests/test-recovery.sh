#!/usr/bin/env bash
set -euo pipefail

# Stage 11 recovery failure-classification suite: unsupported FS, missing shlib, invalid root meta, and poweroff.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
TEST_DIR="$ROOT_DIR/build/tests/recovery-suite"

for cmd in qemu-system-aarch64 mke2fs mkswap timeout grep python3; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] && [ -f "$INITRD" ] || { echo "ERROR: missing kernel or initrd" >&2; exit 1; }

rm -rf "$TEST_DIR"
mkdir -p "$TEST_DIR"/{noetc,noshlib/bin,noshlib/sbin,noshlib/etc,noshlib/proc,noshlib/sys,noshlib/dev}

# 1. Unsupported filesystem (swap)
truncate -s 16M "$TEST_DIR/swap.img"
mkswap -q "$TEST_DIR/swap.img" >/dev/null

# 2. Invalid root metadata (missing /etc)
mkdir -p "$TEST_DIR/noetc"/{bin,sbin,proc,sys,dev}
truncate -s 16M "$TEST_DIR/noetc.ext4"
mke2fs -t ext4 -d "$TEST_DIR/noetc" -F -q "$TEST_DIR/noetc.ext4"

# 3. Missing shared library (dynamically linked Arch ARM /sbin/init without /lib/ld-linux-aarch64.so.1)
if [ -x "$ROOT_DIR/build/archarm-rootfs/usr/lib/systemd/systemd" ]; then
  cp "$ROOT_DIR/build/archarm-rootfs/usr/lib/systemd/systemd" "$TEST_DIR/noshlib/sbin/init"
else
  cp "$ROOT_DIR/build/archarm-rootfs/usr/bin/true" "$TEST_DIR/noshlib/sbin/init"
fi
truncate -s 16M "$TEST_DIR/noshlib.ext4"
mke2fs -t ext4 -d "$TEST_DIR/noshlib" -F -q "$TEST_DIR/noshlib.ext4"

run_q() {
  local log="$1" img="$2" append="$3"
  timeout 30 qemu-system-aarch64 \
    -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
    -kernel "$KIMG" -initrd "$INITRD" \
    -drive "file=$img,if=none,format=raw,id=hd0" \
    -device virtio-blk-device,drive=hd0 \
    -append "$append" < /dev/null > "$log" 2>&1 || true
}

echo "=== Test 1: Unsupported filesystem (swap) ==="
run_q "$TEST_DIR/t_unsup.log" "$TEST_DIR/swap.img" "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
grep -qF "BOOT FAILED [ERR_UNSUPPORTED_FS]" "$TEST_DIR/t_unsup.log"
echo "  [PASS] Unsupported filesystem classified as ERR_UNSUPPORTED_FS"

echo "=== Test 2: Invalid root metadata (missing /etc) ==="
run_q "$TEST_DIR/t_noetc.log" "$TEST_DIR/noetc.ext4" "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
grep -qF "BOOT FAILED [ERR_INVALID_ROOT_META]" "$TEST_DIR/t_noetc.log"
echo "  [PASS] Missing /etc classified as ERR_INVALID_ROOT_META"

echo "=== Test 3: Missing dynamic linker (ERR_MISSING_SHLIB) ==="
run_q "$TEST_DIR/t_noshlib.log" "$TEST_DIR/noshlib.ext4" "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
grep -qF "BOOT FAILED [ERR_MISSING_SHLIB]" "$TEST_DIR/t_noshlib.log"
echo "  [PASS] Missing ld-linux-aarch64.so.1 classified as ERR_MISSING_SHLIB"

echo "=== Test 4: Interactive Recovery Poweroff (option 8) ==="
python3 - "$KIMG" "$INITRD" "$TEST_DIR/t_pwroff.log" <<'PY'
import os, pty, select, subprocess, sys, time
kimg, initrd, log_path = sys.argv[1:4]
cmd = ["qemu-system-aarch64", "-M", "virt", "-cpu", "cortex-a55", "-m", "512M", "-nographic", "-no-reboot", "-kernel", kimg, "-initrd", initrd, "-append", "console=ttyAMA0 root=/dev/vdz"]
mfd, sfd = pty.openpty()
proc = subprocess.Popen(cmd, stdin=sfd, stdout=sfd, stderr=sfd, close_fds=True)
os.close(sfd)
buf = bytearray()
sent = False
dl = time.monotonic() + 30
while time.monotonic() < dl:
    r, _, _ = select.select([mfd], [], [], 0.25)
    if mfd in r:
        try: chunk = os.read(mfd, 4096)
        except OSError: break
        if not chunk: break
        buf.extend(chunk)
        txt = buf.decode("utf-8", errors="replace")
        if not sent and "Select [1-8]:" in txt:
            os.write(mfd, b"8\r")
            sent = True
        if sent and "Powering off..." in txt:
            break
    if proc.poll() is not None: break
if proc.poll() is None:
    try: proc.wait(timeout=15)
    except subprocess.TimeoutExpired: proc.terminate(); proc.wait()
open(log_path, "wb").write(bytes(buf))
os.close(mfd)
PY
grep -qF "Powering off..." "$TEST_DIR/t_pwroff.log"
echo "  [PASS] Interactive Recovery option 8 powered off cleanly"

echo "TEST_RECOVERY_SUITE: VERIFIED"
