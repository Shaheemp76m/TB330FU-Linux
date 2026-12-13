#!/usr/bin/env bash
set -euo pipefail

# Host-only QEMU system boot and failure-injection test suite for TB330FU-Linux stage1.
# Uses disposable ext4 images under build/tests/ (requires no root/sudo via mke2fs -d).
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KIMG="$ROOT_DIR/build/qemu-kernel/arch/arm64/boot/Image"
INITRD="$ROOT_DIR/build/boot/stage1.cpio"
BUSYBOX="$ROOT_DIR/build/boot/busybox"
TEST_DIR="$ROOT_DIR/build/tests"

for cmd in qemu-system-aarch64 mke2fs timeout python3; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done
[ -f "$KIMG" ] || { echo "ERROR: missing $KIMG (run scripts/build-qemu-kernel.sh)" >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERROR: missing $INITRD (run scripts/pack-stage1-ramdisk.sh)" >&2; exit 1; }
[ -x "$BUSYBOX" ] || { echo "ERROR: missing $BUSYBOX (run scripts/build-busybox.sh)" >&2; exit 1; }

rm -rf "$TEST_DIR"
mkdir -p "$TEST_DIR"

make_disposable_rootfs() {
  local name="$1"
  local with_init="$2"
  local dir="$TEST_DIR/root-$name"
  local img="$TEST_DIR/$name.ext4"

  rm -rf "$dir"
  mkdir -p "$dir"/{bin,sbin,etc,proc,sys,dev,tmp}
  cp "$BUSYBOX" "$dir/bin/busybox"
  ln -sf /bin/busybox "$dir/bin/sh"

  if [ "$with_init" = "1" ]; then
    cat > "$dir/sbin/init" <<'INITSH'
#!/bin/sh
echo ""
echo "TB330FU-Linux (QEMU Terminal-First Test)"
echo "Kernel: $(/bin/busybox uname -r)"
echo "Architecture: $(/bin/busybox uname -m)"
echo "[ OK ] Init system started"
echo "tb330fu login: root (auto-test)"
echo "TEST_SHELL_CMD_OK"
/bin/busybox poweroff -f
INITSH
    chmod 0755 "$dir/sbin/init"
  fi

  truncate -s 16M "$img"
  mke2fs -t ext4 -d "$dir" -F -q "$img"
}

run_qemu_capture() {
  local log="$1"
  local drive_arg="$2"
  local append="$3"
  local input_str="${4:-}"

  if [ -n "$input_str" ]; then
    python3 - "$KIMG" "$INITRD" "$log" "$drive_arg" "$append" "$input_str" <<'PY'
import os, pty, select, shlex, subprocess, sys, time
kimg, initrd, log_path, drive_arg, append, input_str = sys.argv[1:7]
cmd = [
    "qemu-system-aarch64", "-M", "virt", "-cpu", "cortex-a55", "-m", "512M",
    "-nographic", "-no-reboot", "-kernel", kimg, "-initrd", initrd,
    *shlex.split(drive_arg), "-append", append,
]
mfd, sfd = pty.openpty()
proc = subprocess.Popen(cmd, stdin=sfd, stdout=sfd, stderr=sfd, close_fds=True)
os.close(sfd)
buf = bytearray()
def wait_for(pats, timeout_s=45):
    dl = time.monotonic() + timeout_s
    while time.monotonic() < dl:
        r, _, _ = select.select([mfd], [], [], 0.25)
        if mfd in r:
            try: chunk = os.read(mfd, 4096)
            except OSError: break
            if not chunk: break
            buf.extend(chunk)
            txt = buf.decode("utf-8", errors="replace")
            if any(p in txt for p in pats): return True
        if proc.poll() is not None: break
    return False
try:
    wait_for(["tb330fu login:", "Select [1-8]:"], 45)
    for line in input_str.encode("utf-8").decode("unicode_escape").split("\n"):
        if line == "" and "tb330fu login:" not in buf.decode("utf-8", errors="replace"):
            continue
        os.write(mfd, (line + "\r").encode("utf-8"))
        time.sleep(0.8)
    wait_for(["TEST_SHELL_CMD_OK", "EMERG_SHELL_OK", "Rebooting..."], 25)
    time.sleep(0.5)
    proc.terminate()
    proc.wait(timeout=10)
finally:
    open(log_path, "wb").write(bytes(buf))
    try: os.close(mfd)
    except OSError: pass
    if proc.poll() is None: proc.kill(); proc.wait()
PY
  else
    timeout 20 qemu-system-aarch64 \
      -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
      -kernel "$KIMG" -initrd "$INITRD" \
      $drive_arg -append "$append" < /dev/null > "$log" 2>&1 || true
  fi
}

assert_grep() {
  local file="$1"
  local pattern="$2"
  local label="$3"
  if grep -qF "$pattern" "$file"; then
    echo "  [PASS] $label"
  else
    echo "  [FAIL] $label (missing '$pattern')"
    tail -n 30 "$file"
    exit 1
  fi
}

echo "=== Preparing disposable ext4 test images ==="
"$ROOT_DIR/scripts/build-terminal-rootfs.sh"
cp "$TEST_DIR/terminal-rootfs.ext4" "$TEST_DIR/ok.ext4"
make_disposable_rootfs "noinit" "0"
truncate -s 16M "$TEST_DIR/corrupt.ext4"

echo "=== Test 1: Happy Path (Terminal-Only Boot, Login, Job-Control TTY, Non-Root User) ==="
run_qemu_capture "$TEST_DIR/t1.log" \
  "-drive file=$TEST_DIR/ok.ext4,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0" \
  "console=ttyAMA0 root=/dev/vda" \
  "tb330fu\n\nid\nhostname\nuname -m\ndf -h /\nfree\nps\nip addr show lo\necho TEST_SHELL_CMD_OK\n"
assert_grep "$TEST_DIR/t1.log" "TB330FU STAGE1: stage=09_SWITCH_ROOT" "stage1 reached switch_root"
assert_grep "$TEST_DIR/t1.log" "[ OK ] Init system started" "init started on real root"
assert_grep "$TEST_DIR/t1.log" "[ OK ] Essential services started" "rcS services started"
assert_grep "$TEST_DIR/t1.log" "tb330fu login:" "getty login prompt appeared"
assert_grep "$TEST_DIR/t1.log" "uid=1000(tb330fu)" "logged in as non-root user tb330fu"
assert_grep "$TEST_DIR/t1.log" "TEST_SHELL_CMD_OK" "terminal shell command executed"
if grep -qF "can't access tty" "$TEST_DIR/t1.log"; then
  echo "  [FAIL] job control warning 'can't access tty' still present!"
  exit 1
else
  echo "  [PASS] no 'can't access tty' warning (job control active)"
fi

echo "=== Test 2: Missing Root Device (/dev/vdz) ==="
run_qemu_capture "$TEST_DIR/t2.log" "" \
  "console=ttyAMA0 root=/dev/vdz tb330fu.test_noninteractive=1"
assert_grep "$TEST_DIR/t2.log" "TB330FU-Linux — Emergency Recovery" "entered recovery mode"
assert_grep "$TEST_DIR/t2.log" "BOOT FAILED [ERR_NO_STORAGE]" "classified ERR_NO_STORAGE"
assert_grep "$TEST_DIR/t2.log" "Last successful stage: 04_HARDWARE_DISCOVERY" "tracked last stage 04"
assert_grep "$TEST_DIR/t2.log" "[ FAIL ] Storage controller / device detected" "classified storage failure"

echo "=== Test 3: Missing /sbin/init ==="
run_qemu_capture "$TEST_DIR/t3.log" \
  "-drive file=$TEST_DIR/noinit.ext4,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0" \
  "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
assert_grep "$TEST_DIR/t3.log" "TB330FU-Linux — Emergency Recovery" "entered recovery mode"
assert_grep "$TEST_DIR/t3.log" "BOOT FAILED [ERR_MISSING_INIT]" "classified ERR_MISSING_INIT"
assert_grep "$TEST_DIR/t3.log" "Last successful stage: 07_ROOT_MOUNTED" "tracked last stage 07"
assert_grep "$TEST_DIR/t3.log" "[ FAIL ] /sbin/init & runtime validated" "classified missing init"

echo "=== Test 4: Corrupted Root Filesystem ==="
run_qemu_capture "$TEST_DIR/t4.log" \
  "-drive file=$TEST_DIR/corrupt.ext4,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0" \
  "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
assert_grep "$TEST_DIR/t4.log" "TB330FU-Linux — Emergency Recovery" "entered recovery mode"
assert_grep "$TEST_DIR/t4.log" "BOOT FAILED [ERR_CORRUPT_FS]" "classified ERR_CORRUPT_FS"
assert_grep "$TEST_DIR/t4.log" "Last successful stage: 06_ROOT_DETECTED" "tracked last stage 06"
assert_grep "$TEST_DIR/t4.log" "[ FAIL ] Root filesystem mounted" "classified mount failure"

echo "=== Test 5: Interactive Emergency Shell & Diagnostics ==="
run_qemu_capture "$TEST_DIR/t5.log" "" \
  "console=ttyAMA0 root=/dev/vdz" \
  "2\n5\n1\necho EMERG_SHELL_OK\nexit\n7\n"
assert_grep "$TEST_DIR/t5.log" "TB330FU-Linux — Emergency Recovery" "entered interactive recovery mode"
assert_grep "$TEST_DIR/t5.log" "EMERG_SHELL_OK" "emergency shell executed command"

echo ""
echo "ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED"
