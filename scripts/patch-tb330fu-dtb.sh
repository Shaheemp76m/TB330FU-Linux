#!/usr/bin/env bash
set -euo pipefail

# Patch TB330FU Android DT table (from stock vendor_boot) for native Linux boot:
#   1. Remove dvfsrc-vcore-supply and req-vcore from /mmc@11230000 and /mmc@11240000
#      so fw_devlink does not stall mtk-mmc probe when dvfsrc is not loaded.
#   2. Add regulator-always-on to ldo_vdram2 so regulator_late_cleanup does not
#      power off DRAM VDDQ 30s after boot.
#   3. Disable /mmc@11240000 (SD) to avoid spurious card-detect interrupts.
#
# Usage: patch-tb330fu-dtb.sh <stock_dtb_table> <out_dtb_table>

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <stock_dtb_table> <out_dtb_table>" >&2
    exit 1
fi

IN_DTB="$1"
OUT_DTB="$2"

for cmd in fdtput fdtget dtc python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing $cmd" >&2; exit 1; }
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
FDT="$TMP_DIR/fdt.dtb"

python3 - "$IN_DTB" "$FDT" <<'PY'
import struct, sys
t = open(sys.argv[1], "rb").read()
magic, total, hs, es, cnt, eo, pg, ver = struct.unpack(">8I", t[:32])
assert magic == 0xd7b7ab1e and cnt == 1 and total == len(t), (hex(magic), cnt, total, len(t))
size, off = struct.unpack(">2I", t[eo:eo + 8])
open(sys.argv[2], "wb").write(t[off:off + size])
PY

for node in /mmc@11230000 /mmc@11240000; do
    fdtput -d "$FDT" "$node" dvfsrc-vcore-supply 2>/dev/null || true
    fdtput -d "$FDT" "$node" req-vcore 2>/dev/null || true
done

fdtput "$FDT" /pwrap@1000d000/mt6358-pmic/mt6358regulator/ldo_vdram2 regulator-always-on
fdtput -t s "$FDT" /mmc@11240000 status disabled

python3 - "$FDT" "$IN_DTB" "$OUT_DTB" <<'PY'
import struct, sys
fdt = open(sys.argv[1], "rb").read()
ref = open(sys.argv[2], "rb").read()
magic, total, hs, es, cnt, eo, pg, ver = struct.unpack(">8I", ref[:32])
r_size, r_off, r_id, r_rev, c0, c1, c2, c3 = struct.unpack(">8I", ref[eo:eo + 32])
assert struct.unpack(">I", fdt[4:8])[0] == len(fdt)
out = (
    struct.pack(">8I", magic, 64 + len(fdt), hs, es, 1, eo, pg, ver)
    + struct.pack(">8I", len(fdt), 64, r_id, r_rev, c0, c1, c2, c3)
    + fdt
)
open(sys.argv[3], "wb").write(out)
print(f"Patched DT table: {len(out)} bytes (FDT {len(fdt)} bytes)")
PY
