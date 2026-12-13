#!/usr/bin/env bash
set -euo pipefail

# Stage 11G/H: Update failure, category guard, incomplete bundle, and rollback test suite.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
UPDATER="$ROOT_DIR/rootfs/overlay/usr/local/sbin/tb330fu-update"
MAKER="$ROOT_DIR/scripts/make-update-bundle.sh"
TDIR="$ROOT_DIR/build/tests/update-recovery-suite"

"$ROOT_DIR/tests/test-tb330fu-update.sh"

rm -rf "$TDIR"
mkdir -p "$TDIR"/{keys,payload/etc,boot_payload/boot,target/etc}
echo "keep_me" > "$TDIR/target/etc/app.conf"
echo "new_app" > "$TDIR/payload/etc/app.conf"
echo "dummy_boot" > "$TDIR/boot_payload/boot/boot.img"

openssl genpkey -algorithm ed25519 -out "$TDIR/keys/priv.pem" >/dev/null 2>&1
openssl pkey -in "$TDIR/keys/priv.pem" -pubout -out "$TDIR/keys/pub.pem" >/dev/null 2>&1

echo "=== Test 1: Incomplete bundle (missing payload file after signing) ==="
BUNDLE_INC="$TDIR/inc.tar.gz"
"$MAKER" "0.3.0" "userspace-overlay" "$TDIR/payload" "$TDIR/keys/priv.pem" "$BUNDLE_INC" >/dev/null
mkdir -p "$TDIR/inc_dir"
tar -xzf "$BUNDLE_INC" -C "$TDIR/inc_dir"
rm -f "$TDIR/inc_dir/payload/etc/app.conf"
if "$UPDATER" apply "$TDIR/inc_dir" --root "$TDIR/target" --pubkey "$TDIR/keys/pub.pem" 2>/dev/null; then
  echo "FAIL: incomplete bundle should be rejected" >&2
  exit 1
fi
[ "$(cat "$TDIR/target/etc/app.conf")" = "keep_me" ]
echo "  [PASS] Incomplete bundle rejected and target untouched"

echo "=== Test 2: Category guard for boot-artifacts ==="
BUNDLE_BOOT="$TDIR/boot.tar.gz"
"$MAKER" "0.3.1" "boot-artifacts" "$TDIR/boot_payload" "$TDIR/keys/priv.pem" "$BUNDLE_BOOT" >/dev/null
if "$UPDATER" apply "$BUNDLE_BOOT" --root "$TDIR/target" --pubkey "$TDIR/keys/pub.pem" 2>/dev/null; then
  echo "FAIL: boot-artifacts should require --allow-boot-artifacts" >&2
  exit 1
fi
"$UPDATER" apply "$BUNDLE_BOOT" --root "$TDIR/target" --pubkey "$TDIR/keys/pub.pem" --allow-boot-artifacts >/dev/null
[ -f "$TDIR/target/boot/boot.img" ]
"$UPDATER" rollback --root "$TDIR/target" >/dev/null
[ ! -e "$TDIR/target/boot/boot.img" ]
echo "  [PASS] boot-artifacts guard enforced and rollback removed staged artifact"

echo "TEST_UPDATE_RECOVERY_SUITE: VERIFIED"
