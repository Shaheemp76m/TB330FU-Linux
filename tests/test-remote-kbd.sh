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

# Session 2: test OSC 3008 (systemd shell integration), OSC 0, DCS, charset ESC ( B, and reconnect
{
  B64_OSC="$(printf '\033]3008;user=tb330fu;hostname=tb330fu;bootid=deadbeef;pid=123;cwd=/home/tb330fu;type=command\033\\\033]0;HIDDEN_TITLE\007\033PHIDDEN_DCS\033\\\033(B' | base64 -w0)"
  printf 'echo %s | base64 -d\r' "$B64_OSC"
  sleep 0.08
  printf 'echo AFTER_OSC_RECONNECT_OK\r'
  sleep 0.08
  printf '\x1b[A\x1bOP'
  sleep 0.08
  printf 'exit\r'
} | "$B/tb330fu-kbd-server-host" --sock="$SOCK"

wait "$TTY_PID" || true

# Verify Session 1 + Session 2 output is present AND OSC/DCS payloads did NOT leak onto the terminal grid
grep -q 'STAGE26_OK_ABC_123' "$DUMP"
grep -q 'LONG_0000000000' "$DUMP"
grep -q 'BS_OK' "$DUMP"
grep -q 'AFTER_OSC_RECONNECT_OK' "$DUMP"
if grep -qE 'user=tb330fu|bootid=deadbeef|type=command|HIDDEN_TITLE|HIDDEN_DCS' "$DUMP"; then
  echo "ERROR: leaked OSC/DCS metadata in terminal dump" >&2
  cat "$DUMP" >&2
  exit 1
fi
grep -q 'rejected malformed input frame' "$TDIR/tty.log"
echo "  [PASS] OSC 3008 / OSC 0 / DCS / charset / PTY / reconnect / malformed frame rejection verified"

echo "=== Test 4: Verify clear (ESC[H ESC[J) ==="
SOCK2="$TDIR/clear.sock"
DUMP2="$TDIR/clear_screen.txt"
"$B/tb330fu-tty-host" --test-pty-sock="$SOCK2" --dump="$DUMP2" 2>/dev/null &
TTY_PID2=$!
for _ in $(seq 1 40); do
  [ -S "$SOCK2" ] && break
  sleep 0.05
done
{
  printf 'echo BEFORE_CLEAR_MARKER\r'
  sleep 0.08
  printf 'printf "\\033[H\\033[J"\r'
  sleep 0.08
  printf 'echo AFTER_CLEAR_MARKER\r'
  sleep 0.08
  printf 'exit\r'
} | "$B/tb330fu-kbd-server-host" --sock="$SOCK2"
wait "$TTY_PID2" || true
if grep -q 'BEFORE_CLEAR_MARKER' "$DUMP2"; then
  echo "ERROR: BEFORE_CLEAR_MARKER remained after clear" >&2
  exit 1
fi
grep -q 'AFTER_CLEAR_MARKER' "$DUMP2"
echo "  [PASS] clear (ESC[H ESC[J) cleared previous text cleanly"
echo "TEST_REMOTE_KBD_SUITE: VERIFIED"
