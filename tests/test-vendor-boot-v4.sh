#!/usr/bin/env bash
set -euo pipefail

# Stage 12F: Synthetic & working-copy round-trip test suite for vendor_boot v4 repacker & validator.
# Never modifies firmware/ or any working copy in place.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPACK="$ROOT_DIR/scripts/repack-vendor-boot-v4.py"
VALIDATE="$ROOT_DIR/scripts/validate-vendor-boot-v4.sh"
TDIR="$ROOT_DIR/build/tests/vendor-boot-suite"
WC_VBOOT="$ROOT_DIR/firmware-analysis/working-copies/vendor_boot.img"
STAGE1_LZ4="$ROOT_DIR/build/boot/stage1.cpio.lz4"

rm -rf "$TDIR"
mkdir -p "$TDIR"

echo "=== Test 1: Synthetic valid vendor_boot v4 + negative corruption tests ==="
python3 - "$ROOT_DIR/scripts" "$TDIR" <<'PY'
import os, struct, sys
sys.path.insert(0, sys.argv[1])
rb = __import__("repack-vendor-boot-v4")
tdir = sys.argv[2]

base = {
    "page_size": 4096,
    "k_addr": 0x40080000,
    "r_addr": 0x47c80000,
    "tags_addr": 0x4bc80000,
    "name": b"tb330fu".ljust(16, b"\x00"),
    "dtb_addr": 0x4bc80000,
    "cmdline": b"bootopt=64S3",
    "dtb": b"DTB_PAYLOAD_TEST",
    "bootconfig": b"androidboot.test=1\n",
    "fragments": [
        {"index": 0, "name": "", "type": 1, "board_id": b"\x00"*64, "data": b"FRAG0_DATA"},
        {"index": 1, "name": "recovery", "type": 2, "board_id": b"\x00"*64, "data": b"FRAG1_REC"},
        {"index": 2, "name": "init_boot", "type": 1, "board_id": b"\x00"*64, "data": b"FRAG2_INIT"},
    ],
}
valid_img = rb.build_vendor_boot_v4(base)
open(f"{tdir}/syn_valid.img", "wb").write(valid_img)
rb.parse_vendor_boot_v4(valid_img)
print("  [PASS] Synthetic valid multi-fragment v4 + DTB + bootconfig")

def must_fail(label, blob):
    try:
        rb.parse_vendor_boot_v4(blob)
    except ValueError:
        print(f"  [PASS] Rejected: {label}")
        return
    raise AssertionError(f"Expected failure for {label}")

must_fail("missing header / truncated", valid_img[:512])
must_fail("invalid magic", b"BADMAGIC" + valid_img[8:])
must_fail("truncated body", valid_img[:-4096])

bad_align = bytearray(valid_img)
struct.pack_into("<I", bad_align, 8, 1024)
must_fail("incorrect page_size alignment (1024)", bytes(bad_align))

bad_cnt = bytearray(valid_img)
struct.pack_into("<I", bad_cnt, 2116, 0)
must_fail("invalid fragment count (0)", bytes(bad_cnt))

# Corrupt VRT entry 1 offset to overlap entry 0
off_vrt = 4096 + 4096 + 4096
bad_ov = bytearray(valid_img)
struct.pack_into("<I", bad_ov, off_vrt + 108 + 4, 2)
must_fail("overlapping fragments", bytes(bad_ov))

bad_off = bytearray(valid_img)
struct.pack_into("<I", bad_off, off_vrt + 4, 999999)
must_fail("out-of-bounds fragment offset", bytes(bad_off))

bad_empty = bytearray(valid_img)
struct.pack_into("<I", bad_empty, off_vrt, 0)
must_fail("empty fragment (size=0)", bytes(bad_empty))

bad_type = bytearray(valid_img)
struct.pack_into("<I", bad_type, off_vrt + 8, 99)
must_fail("unknown fragment type (99)", bytes(bad_type))
PY

"$VALIDATE" "$TDIR/syn_valid.img" >/dev/null
echo "  [PASS] Validator accepted synthetic vendor_boot v4"

if [ -f "$WC_VBOOT" ] && [ -f "$STAGE1_LZ4" ]; then
  echo "=== Test 2: Working-copy round-trip & vendor_ramdisk02 stage1 swap ==="
  python3 "$REPACK" --input "$WC_VBOOT" --output "$TDIR/wc_noop.img" >/dev/null
  "$VALIDATE" "$TDIR/wc_noop.img" "$WC_VBOOT" >/dev/null
  echo "  [PASS] Working-copy no-op repack preserved all 3 fragments, DTB, and bootconfig"

  python3 "$REPACK" --input "$WC_VBOOT" --output "$TDIR/wc_stage1.img" --replace-fragment "init_boot=$STAGE1_LZ4" >/dev/null
  "$VALIDATE" "$TDIR/wc_stage1.img" "$WC_VBOOT" "init_boot" >/dev/null
  echo "  [PASS] Working-copy vendor_ramdisk02 (init_boot) swap preserved vendor_ramdisk00, recovery, and DTB"
fi

echo "TEST_VENDOR_BOOT_V4_SUITE: VERIFIED"
