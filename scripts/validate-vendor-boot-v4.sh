#!/usr/bin/env bash
set -euo pipefail

# Offline validator for Android vendor_boot v4 images.
# Usage: validate-vendor-boot-v4.sh <target.img> [reference.img] [replaced_index_or_name]

[ "$#" -ge 1 ] || { echo "Usage: $0 <target.img> [reference.img] [replaced_index]" >&2; exit 1; }
TARGET="$1"
REF="${2:-}"
REPLACED="${3:-}"

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT_DIR/build/tests/vendor-boot-validate"

[ -f "$TARGET" ] || { echo "ERROR: missing $TARGET" >&2; exit 1; }
rm -rf "$WORK"
mkdir -p "$WORK/target" "$WORK/ref"

python3 - "$TARGET" "$REF" "$REPLACED" "$ROOT_DIR/scripts" <<'PY'
import hashlib, os, sys
sys.path.insert(0, sys.argv[4])
repack = __import__("repack-vendor-boot-v4")

target_path, ref_path, replaced, _ = sys.argv[1:5]
with open(target_path, "rb") as f:
    raw = f.read()
t = repack.parse_vendor_boot_v4(raw)
print(f"[PASS] Header v4 valid: page_size={t['page_size']} dtb={len(t['dtb'])}B bootconfig={len(t['bootconfig'])}B fragments={len(t['fragments'])}")
for fr in t["fragments"]:
    print(f"  frag[{fr['index']}]: name={fr['name']!r} type={fr['type']} off={fr['offset']} size={fr['size']} sha256={hashlib.sha256(fr['data']).hexdigest()[:16]}...")

if ref_path:
    with open(ref_path, "rb") as f:
        r = repack.parse_vendor_boot_v4(f.read())
    assert len(t["fragments"]) == len(r["fragments"]), "Fragment count changed!"
    assert hashlib.sha256(t["dtb"]).digest() == hashlib.sha256(r["dtb"]).digest(), "DTB checksum mismatch!"
    assert hashlib.sha256(t["bootconfig"]).digest() == hashlib.sha256(r["bootconfig"]).digest(), "Bootconfig checksum mismatch!"
    for tf, rf in zip(t["fragments"], r["fragments"]):
        assert tf["name"] == rf["name"] and tf["type"] == rf["type"], f"Fragment {tf['index']} metadata changed!"
        if str(tf["index"]) != replaced and tf["name"] != replaced:
            assert hashlib.sha256(tf["data"]).digest() == hashlib.sha256(rf["data"]).digest(), f"Preserved fragment {tf['index']} altered!"
    print("[PASS] Reference comparison: DTB, bootconfig, fragment order/types, and preserved fragments match SHA-256")
PY

if command -v unpack_bootimg >/dev/null 2>&1; then
  unpack_bootimg --boot_img "$TARGET" --out "$WORK/target" >/dev/null
  echo "[PASS] unpack_bootimg extracted vendor_boot v4 cleanly"
fi
echo "VENDOR_BOOT_V4_VALIDATION: VERIFIED"
