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
    (
      sleep 12
      printf "%b" "$input_str" | while IFS= read -r line; do
        printf "%s\n" "$line"
        sleep 1
      done
    ) | timeout 45 qemu-system-aarch64 \
      -M virt -cpu cortex-a55 -m 512M -nographic -no-reboot \
      -kernel "$KIMG" -initrd "$INITRD" \
      $drive_arg -append "$append" > "$log" 2>&1 || true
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
assert_grep "$TEST_DIR/t1.log" "TB330FU STAGE1: stage=10_SWITCH_ROOT" "stage1 reached switch_root"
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
assert_grep "$TEST_DIR/t2.log" "TB330FU-Linux — RECOVERY MODE" "entered recovery mode"
assert_grep "$TEST_DIR/t2.log" "Last successful stage: 05_INITRAMFS_START" "tracked last stage 05"
assert_grep "$TEST_DIR/t2.log" "[ FAIL ] Storage controller / device detected" "classified storage failure"

echo "=== Test 3: Missing /sbin/init ==="
run_qemu_capture "$TEST_DIR/t3.log" \
  "-drive file=$TEST_DIR/noinit.ext4,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0" \
  "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
assert_grep "$TEST_DIR/t3.log" "TB330FU-Linux — RECOVERY MODE" "entered recovery mode"
assert_grep "$TEST_DIR/t3.log" "Last successful stage: 09_ROOT_MOUNTED" "tracked last stage 09"
assert_grep "$TEST_DIR/t3.log" "[ FAIL ] /sbin/init validated" "classified missing init"

echo "=== Test 4: Corrupted Root Filesystem ==="
run_qemu_capture "$TEST_DIR/t4.log" \
  "-drive file=$TEST_DIR/corrupt.ext4,if=none,format=raw,id=hd0 -device virtio-blk-device,drive=hd0" \
  "console=ttyAMA0 root=/dev/vda tb330fu.test_noninteractive=1"
assert_grep "$TEST_DIR/t4.log" "TB330FU-Linux — RECOVERY MODE" "entered recovery mode"
assert_grep "$TEST_DIR/t4.log" "Last successful stage: 07_ROOT_DETECTED" "tracked last stage 07"
assert_grep "$TEST_DIR/t4.log" "[ FAIL ] Root filesystem mounted" "classified mount failure"

echo "=== Test 5: Interactive Emergency Shell & Diagnostics ==="
run_qemu_capture "$TEST_DIR/t5.log" "" \
  "console=ttyAMA0 root=/dev/vdz" \
  "2\n5\n1\necho EMERG_SHELL_OK\nexit\n6\n"
assert_grep "$TEST_DIR/t5.log" "TB330FU-Linux — RECOVERY MODE" "entered interactive recovery mode"
assert_grep "$TEST_DIR/t5.log" "EMERG_SHELL_OK" "emergency shell executed command"

echo ""
echo "ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED"
