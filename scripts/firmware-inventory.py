#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""
Read-only inventory & signature scanner for the immutable TB330FU firmware collection.
Never writes to or modifies anything inside firmware/.
Outputs JSON, CSV, and SHA-256 manifests under firmware-analysis/inventory/.
"""

import csv
import hashlib
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FW_DIR = ROOT / "firmware"
OUT_DIR = ROOT / "firmware-analysis" / "inventory"


def detect_magic(path: Path) -> str:
    try:
        with open(path, "rb") as f:
            head = f.read(64)
    except OSError as e:
        return f"unreadable ({e})"

    if head.startswith(b"ANDROID!"):
        return "android_boot_image"
    if head.startswith(b"VNDRBOOT"):
        return "android_vendor_boot"
    if head.startswith(b"AVB0"):
        return "avb_vbmeta"
    if head.startswith(b"\x3a\xff\x26\xed"):
        return "android_sparse_image"
    if head.startswith(b"\xd7\xb7\xab\x1e"):
        return "android_dtbo_table"
    if head.startswith(b"\xd0\x0d\xfe\xed"):
        return "flattened_device_tree"
    if head.startswith(b"\x7fELF"):
        return "elf_binary"
    if head.startswith(b"PK\x03\x04"):
        return "zip_archive"
    if head.startswith(b"<?xml"):
        return "xml_document"
    if head.startswith(b"\x1f\x8b"):
        return "gzip_compressed"
    if head.startswith(b"MMM"):
        return "mtk_signed_header"
    if path.suffix.lower() in {".txt", ".ini", ".xml", ".map", ".t", ".x"}:
        return "text_or_config"
    return "binary_unknown"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    if not FW_DIR.is_symlink() or not FW_DIR.exists():
        print(f"ERROR: firmware symlink missing or broken: {FW_DIR}", file=sys.stderr)
        return 1

    resolved = FW_DIR.resolve()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    entries = []
    for root, dirs, files in os.walk(resolved):
        dirs.sort()
        files.sort()
        for name in files:
            fp = Path(root) / name
            rel = fp.relative_to(resolved).as_posix()
            st = fp.stat()
            fmt = detect_magic(fp)
            digest = sha256_file(fp)
            entries.append({
                "relative_path": rel,
                "name": name,
                "size_bytes": st.st_size,
                "format": fmt,
                "sha256": digest,
                "status": "VERIFIED_READONLY",
            })

    json_path = OUT_DIR / "firmware-inventory.json"
    csv_path = OUT_DIR / "firmware-inventory.csv"
    sha_path = OUT_DIR / "checksums.sha256"

    with open(json_path, "w", encoding="utf-8") as jf:
        json.dump({
            "firmware_root": str(resolved),
            "file_count": len(entries),
            "total_bytes": sum(e["size_bytes"] for e in entries),
            "files": entries,
        }, jf, indent=2)

    with open(csv_path, "w", newline="", encoding="utf-8") as cf:
        w = csv.DictWriter(cf, fieldnames=["relative_path", "name", "size_bytes", "format", "sha256", "status"], lineterminator="\n")
        w.writeheader()
        w.writerows(entries)

    with open(sha_path, "w", encoding="utf-8") as sf:
        for e in entries:
            sf.write(f"{e['sha256']}  {e['relative_path']}\n")

    print(f"Inventoried {len(entries)} files ({sum(e['size_bytes'] for e in entries)} bytes) -> {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
