#!/usr/bin/env python3
"""
Host-only Android vendor_boot v4 parser & deterministic repacker for TB330FU-Linux.
Never modifies input files; never overwrites an existing output unless --force is passed.
"""
import argparse
import hashlib
import os
import struct
import sys

MAGIC = b"VNDRBOOT"
HDR_SIZE_V4 = 2128
VRT_ENTRY_SIZE = 108
VALID_TYPES = {1, 2, 3}  # 1=PLATFORM, 2=RECOVERY, 3=DLKM
MAX_VENDOR_BOOT_BYTES = 64 * 1024 * 1024


def align(val: int, page_size: int) -> int:
    return ((val + page_size - 1) // page_size) * page_size


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def parse_vendor_boot_v4(raw: bytes) -> dict:
    if len(raw) < HDR_SIZE_V4:
        raise ValueError(f"Image too small for v4 header ({len(raw)} < {HDR_SIZE_V4})")
    hdr = raw[:HDR_SIZE_V4]
    magic, ver, page_size, k_addr, r_addr, r_size = struct.unpack("<8s5I", hdr[:28])
    if magic != MAGIC:
        raise ValueError(f"Invalid magic {magic!r}, expected {MAGIC!r}")
    if ver != 4:
        raise ValueError(f"Unsupported vendor_boot version {ver}, expected 4")
    if page_size < 2048 or (page_size & (page_size - 1)) != 0:
        raise ValueError(f"Invalid page_size {page_size}")

    cmdline = hdr[28:28 + 2048].split(b"\x00", 1)[0]
    tags_addr, name, hdr_size, dtb_size, dtb_addr = struct.unpack("<I16sIIQ", hdr[2076:2112])
    vrt_size, vrt_entry_num, vrt_entry_size, bootconfig_size = struct.unpack("<4I", hdr[2112:2128])

    if hdr_size != HDR_SIZE_V4:
        raise ValueError(f"Unexpected header_size {hdr_size}, expected {HDR_SIZE_V4}")
    if vrt_entry_num == 0 or vrt_entry_size != VRT_ENTRY_SIZE:
        raise ValueError(f"Invalid ramdisk table: entries={vrt_entry_num}, entry_size={vrt_entry_size}")
    if vrt_size != vrt_entry_num * vrt_entry_size:
        raise ValueError(f"vrt_size mismatch ({vrt_size} != {vrt_entry_num * vrt_entry_size})")

    off_ram = align(hdr_size, page_size)
    off_dtb = off_ram + align(r_size, page_size)
    off_vrt = off_dtb + align(dtb_size, page_size)
    off_bc = off_vrt + align(vrt_size, page_size)
    min_end = off_bc + align(bootconfig_size, page_size)
    if len(raw) < min_end:
        raise ValueError(f"Truncated image: len={len(raw)} < required={min_end}")

    ramdisk_blob = raw[off_ram:off_ram + r_size]
    dtb_blob = raw[off_dtb:off_dtb + dtb_size]
    vrt_blob = raw[off_vrt:off_vrt + vrt_size]
    bc_blob = raw[off_bc:off_bc + bootconfig_size]

    fragments = []
    occupied = []
    for idx in range(vrt_entry_num):
        ent = vrt_blob[idx * VRT_ENTRY_SIZE:(idx + 1) * VRT_ENTRY_SIZE]
        e_size, e_off, e_type = struct.unpack("<3I", ent[:12])
        e_name_raw = ent[12:44]
        e_name = e_name_raw.split(b"\x00", 1)[0].decode("ascii", errors="strict")
        board_id = ent[44:108]

        if e_type not in VALID_TYPES:
            raise ValueError(f"Fragment {idx} has unknown type {e_type}")
        if e_size == 0:
            raise ValueError(f"Fragment {idx} ({e_name!r}) is empty (size=0)")
        if e_off + e_size > r_size:
            raise ValueError(f"Fragment {idx} out of ramdisk bounds ({e_off}+{e_size} > {r_size})")
        for prev_idx, p_start, p_end in occupied:
            if not (e_off + e_size <= p_start or e_off >= p_end):
                raise ValueError(f"Fragment {idx} overlaps fragment {prev_idx}")
        occupied.append((idx, e_off, e_off + e_size))
        fragments.append({
            "index": idx,
            "name": e_name,
            "type": e_type,
            "offset": e_off,
            "size": e_size,
            "board_id": board_id,
            "data": ramdisk_blob[e_off:e_off + e_size],
        })

    return {
        "page_size": page_size,
        "k_addr": k_addr,
        "r_addr": r_addr,
        "tags_addr": tags_addr,
        "name": name,
        "dtb_addr": dtb_addr,
        "cmdline": cmdline,
        "dtb": dtb_blob,
        "bootconfig": bc_blob,
        "fragments": fragments,
    }


def build_vendor_boot_v4(parsed: dict) -> bytes:
    page_size = parsed["page_size"]
    fragments = parsed["fragments"]
    ramdisk_parts = []
    vrt_parts = []
    cur_off = 0

    for frag in fragments:
        data = frag["data"]
        if len(data) == 0:
            raise ValueError(f"Refusing to pack empty fragment {frag['index']}")
        if frag["type"] not in VALID_TYPES:
            raise ValueError(f"Invalid fragment type {frag['type']}")
        ramdisk_parts.append(data)
        name_bytes = frag["name"].encode("ascii")
        if len(name_bytes) > 32:
            raise ValueError(f"Fragment name too long: {frag['name']}")
        ent = struct.pack("<3I", len(data), cur_off, frag["type"])
        ent += name_bytes.ljust(32, b"\x00")
        ent += frag["board_id"]
        assert len(ent) == VRT_ENTRY_SIZE
        vrt_parts.append(ent)
        cur_off += len(data)

    ramdisk_blob = b"".join(ramdisk_parts)
    vrt_blob = b"".join(vrt_parts)
    dtb_blob = parsed["dtb"]
    bc_blob = parsed["bootconfig"]

    cmdline = parsed["cmdline"]
    if len(cmdline) >= 2048:
        raise ValueError("cmdline exceeds 2047 bytes")

    hdr = bytearray(HDR_SIZE_V4)
    hdr[:28] = struct.pack("<8s5I", MAGIC, 4, page_size, parsed["k_addr"], parsed["r_addr"], len(ramdisk_blob))
    hdr[28:28 + len(cmdline)] = cmdline
    hdr[2076:2112] = struct.pack("<I16sIIQ", parsed["tags_addr"], parsed["name"], HDR_SIZE_V4, len(dtb_blob), parsed["dtb_addr"])
    hdr[2112:2128] = struct.pack("<4I", len(vrt_blob), len(fragments), VRT_ENTRY_SIZE, len(bc_blob))

    def pad(blob: bytes) -> bytes:
        rem = len(blob) % page_size
        return blob if rem == 0 else blob + b"\x00" * (page_size - rem)

    out = pad(bytes(hdr)) + pad(ramdisk_blob) + pad(dtb_blob) + pad(vrt_blob)
    if len(bc_blob) > 0:
        out += pad(bc_blob)
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description="Offline vendor_boot v4 repacker")
    ap.add_argument("--input", required=True, help="Source vendor_boot.img working copy")
    ap.add_argument("--output", required=True, help="Output vendor_boot.img path")
    ap.add_argument("--replace-fragment", action="append", default=[], help="Replace fragment: <index_or_name>=<file>")
    ap.add_argument("--cmdline", default=None, help="Optional replacement vendor cmdline")
    ap.add_argument("--dtb", default=None, help="Optional replacement Android DT table")
    ap.add_argument("--bootconfig", default=None, help="Optional replacement bootconfig file")
    ap.add_argument("--force", action="store_true", help="Allow overwriting existing --output")
    args = ap.parse_args()

    if os.path.exists(args.output) and not args.force:
        print(f"ERROR: output exists (refusing to overwrite without --force): {args.output}", file=sys.stderr)
        return 1

    with open(args.input, "rb") as f:
        raw = f.read()
    parsed = parse_vendor_boot_v4(raw)
    print(f"Source {args.input}: sha256={sha256_bytes(raw)} fragments={len(parsed['fragments'])} dtb={len(parsed['dtb'])}B bootconfig={len(parsed['bootconfig'])}B")

    for spec in args.replace_fragment:
        if "=" not in spec:
            print(f"ERROR: invalid --replace-fragment '{spec}', expected <index_or_name>=<file>", file=sys.stderr)
            return 1
        target, fpath = spec.split("=", 1)
        with open(fpath, "rb") as rf:
            new_data = rf.read()
        matched = False
        for frag in parsed["fragments"]:
            if str(frag["index"]) == target or frag["name"] == target:
                old_sz = len(frag["data"])
                frag["data"] = new_data
                frag["size"] = len(new_data)
                print(f"Replaced fragment[{frag['index']}] (name={frag['name']!r}, type={frag['type']}): {old_sz}B -> {len(new_data)}B (sha256={sha256_bytes(new_data)})")
                matched = True
                break
        if not matched:
            print(f"ERROR: fragment '{target}' not found", file=sys.stderr)
            return 1

    if args.cmdline is not None:
        parsed["cmdline"] = args.cmdline.encode("ascii")
        print(f"Updated cmdline: {args.cmdline!r}")
    if args.dtb is not None:
        with open(args.dtb, "rb") as df:
            parsed["dtb"] = df.read()
        print(f"Updated dtb: {len(parsed['dtb'])}B")
    if args.bootconfig is not None:
        with open(args.bootconfig, "rb") as bf:
            parsed["bootconfig"] = bf.read()
        print(f"Updated bootconfig: {len(parsed['bootconfig'])}B")

    out_bytes = build_vendor_boot_v4(parsed)
    if len(out_bytes) > MAX_VENDOR_BOOT_BYTES:
        print(f"ERROR: output exceeds 64 MiB partition ({len(out_bytes)} > {MAX_VENDOR_BOOT_BYTES})", file=sys.stderr)
        return 1

    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "wb") as f:
        f.write(out_bytes)
    print(f"Wrote {args.output}: {len(out_bytes)}B sha256={sha256_bytes(out_bytes)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
