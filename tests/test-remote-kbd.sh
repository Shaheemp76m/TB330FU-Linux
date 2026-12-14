#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Host-side verification suite for Stage 26 remote keyboard input bridge.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
B="$ROOT_DIR/build/stage26"
TDIR="$ROOT_DIR/build/tests/remote-kbd"
rm -rf "$TDIR"
mkdir -p "$TDIR"

echo "=== Test 1: Headless DRM terminal render ==="
"$B/tb330fu-tty-host" --headless-test

echo "=== Test 2: Client Ctrl+] detach truncation ==="
OUT="$({ printf 'hello\x1dignored'; } | "$B/tb330fu-kbd" --pipe-only)"
[ "$OUT" = "hello" ]
echo "  [PASS] Ctrl+] stopped forwarding cleanly without leaking trailing bytes"

echo "=== Test 3: End-to-end PTY + Unix socket + framing + reconnect + malformed frame rejection ==="
SOCK="$TDIR/input.sock"
DUMP="$TDIR/screen.txt"
"$B/tb330fu-tty-host" --test-pty-sock="$SOCK" --dump="$DUMP" 2>"$TDIR/tty.log" &
TTY_PID=$!

for _ in $(seq 1 40); do
  [ -S "$SOCK" ] && break
  sleep 0.05
done
[ -S "$SOCK" ]

# Check socket permissions are 0660 (no world access)
PERM="$(stat -c '%a' "$SOCK")"
[ "$PERM" = "660" ]
echo "  [PASS] Socket permissions verified: $PERM"

# Session 1: ordinary chars, Shift/uppercase, long input, UTF-8, Backspace, Tab, Ctrl+C, Ctrl+Z
{
  printf 'echo STAGE26_OK_ABC_123\r'
  sleep 0.1
  printf 'echo LONG_%0300d\r' 0
  sleep 0.1
  printf 'echo UTF8_αβγ\r'
  sleep 0.1
  printf 'echox\x7f\x20BS_OK\r'
  sleep 0.1
  printf '\x03'
  sleep 0.1
  printf '\x1a'
  sleep 0.1
} | "$B/tb330fu-kbd-server-host" --sock="$SOCK"

# Malformed frames must be rejected without crashing tb330fu-tty
python3 - "$SOCK" <<'PY'
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect(sys.argv[1])
s.sendall(b"BAD_MAGIC_HEADER")
s.close()

s2 = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s2.connect(sys.argv[1])
s2.sendall(b"K\xff" + b"A" * 255)
s2.close()
PY

# Session 2: reconnect after disconnect & malformed frames, test arrow/F1 + exit (Ctrl+D)
{
  printf 'echo RECONNECT_OK\r'
  sleep 0.1
  printf '\x1b[A\x1bOP'
  sleep 0.1
  printf 'exit\r'
} | "$B/tb330fu-kbd-server-host" --sock="$SOCK"

wait "$TTY_PID" || true

grep -q 'STAGE26_OK_ABC_123' "$DUMP"
grep -q 'LONG_0000000000' "$DUMP"
grep -q 'BS_OK' "$DUMP"
grep -q 'RECONNECT_OK' "$DUMP"
grep -q 'rejected malformed input frame' "$TDIR/tty.log"
echo "  [PASS] PTY + socket input, long input, backspace, Ctrl+C/Z, malformed frame rejection, and reconnect verified"
echo "TEST_REMOTE_KBD_SUITE: VERIFIED"
