#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
UPDATER="$ROOT_DIR/rootfs/overlay/usr/local/sbin/tb330fu-update"
MAKER="$ROOT_DIR/scripts/make-update-bundle.sh"
TDIR="$ROOT_DIR/build/tests/update-test"

rm -rf "$TDIR"
mkdir -p "$TDIR"/{keys,payload,target/etc}

echo "original_v1" > "$TDIR/target/etc/tb330fu-test.conf"
echo "new_v2" > "$TDIR/payload/etc_new.txt"
mkdir -p "$TDIR/payload/etc"
mv "$TDIR/payload/etc_new.txt" "$TDIR/payload/etc/tb330fu-added.txt"
echo "updated_v2" > "$TDIR/payload/etc/tb330fu-test.conf"

openssl genpkey -algorithm ed25519 -out "$TDIR/keys/priv.pem" >/dev/null 2>&1
openssl pkey -in "$TDIR/keys/priv.pem" -pubout -out "$TDIR/keys/pub.pem" >/dev/null 2>&1

BUNDLE="$TDIR/update-v2.tar.gz"
"$MAKER" "0.2.0" "userspace-overlay" "$TDIR/payload" "$TDIR/keys/priv.pem" "$BUNDLE"

echo "=== Test 1: Verify valid signed bundle ==="
"$UPDATER" verify "$BUNDLE" --pubkey "$TDIR/keys/pub.pem"

echo "=== Test 2: Reject tampered payload ==="
mkdir -p "$TDIR/tamper1"
tar -xzf "$BUNDLE" -C "$TDIR/tamper1"
echo "evil" >> "$TDIR/tamper1/payload/etc/tb330fu-test.conf"
if "$UPDATER" verify "$TDIR/tamper1" --pubkey "$TDIR/keys/pub.pem" 2>/dev/null; then
  echo "FAIL: tampered payload should not verify" >&2
  exit 1
fi
echo "  [PASS] Tampered payload rejected"

echo "=== Test 3: Reject tampered signature ==="
mkdir -p "$TDIR/tamper2"
tar -xzf "$BUNDLE" -C "$TDIR/tamper2"
printf '\x00\xff' > "$TDIR/tamper2/manifest.sig"
if "$UPDATER" verify "$TDIR/tamper2" --pubkey "$TDIR/keys/pub.pem" 2>/dev/null; then
  echo "FAIL: invalid signature should not verify" >&2
  exit 1
fi
echo "  [PASS] Invalid signature rejected"

echo "=== Test 4: Apply update and check target files ==="
"$UPDATER" apply "$BUNDLE" --root "$TDIR/target" --pubkey "$TDIR/keys/pub.pem"
[ "$(cat "$TDIR/target/etc/tb330fu-test.conf")" = "updated_v2" ]
[ "$(cat "$TDIR/target/etc/tb330fu-added.txt")" = "new_v2" ]
echo "  [PASS] Apply updated existing file and added new file"

echo "=== Test 5: Rollback restores original state ==="
"$UPDATER" rollback --root "$TDIR/target"
[ "$(cat "$TDIR/target/etc/tb330fu-test.conf")" = "original_v1" ]
[ ! -e "$TDIR/target/etc/tb330fu-added.txt" ]
echo "  [PASS] Rollback restored original file and removed added file"

echo "TB330FU_UPDATE_SUITE: VERIFIED"
