#!/usr/bin/env python3
"""Offline CRC & ABI verification tool for TB330FU-Linux Phase 3B.

Compares compiled kernel exports (vmlinux.symvers or Module.symvers) against:
  1. Stock boot.img recovered exports (8,961 KMI symbols)
  2. Stock boot-debug.img recovered exports (16,163 full symbols)
  3. All 344 vendor .ko modules (__versions imports + inter-module exports)
"""

from __future__ import annotations

import argparse
import os
import struct
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read_symvers(path: Path) -> dict[str, tuple[int, str]]:
    if path.is_dir():
        for cand in ("Module.symvers", "vmlinux.symvers"):
            if (path / cand).exists():
                path = path / cand
                break
    out: dict[str, tuple[int, str]] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split("\t")
        if len(parts) >= 3:
            out[parts[1]] = (int(parts[0], 16) & 0xFFFFFFFF, parts[2])
    return out


def ko_imports(path: Path) -> dict[str, int]:
    data = path.read_bytes()
    shoff, = struct.unpack_from("<Q", data, 0x28)
    shentsize, shnum, shstrndx = struct.unpack_from("<HHH", data, 0x3A)
    secs = [struct.unpack_from("<IIQQQQ", data, shoff + i * shentsize) for i in range(shnum)]
    stroff = secs[shstrndx][4]
    for name_off, _, _, _, off, size in secs:
        end = data.index(b"\0", stroff + name_off)
        if data[stroff + name_off:end] == b"__versions":
            out: dict[str, int] = {}
            for p in range(off, off + size, 64):
                crc, = struct.unpack_from("<Q", data, p)
                sym = data[p + 8:p + 64].split(b"\0", 1)[0].decode("utf-8", errors="replace")
                if sym:
                    out[sym] = crc & 0xFFFFFFFF
            return out
    return {}


def collect_vendor_exports(dirs: list[Path]) -> set[str]:
    syms: set[str] = set()
    kos = [str(p) for d in dirs if d.exists() for p in sorted(d.rglob("*.ko"))]
    if not kos:
        return syms
    out = subprocess.check_output(["llvm-nm", "--defined-only", "-g", *kos], text=True, stderr=subprocess.DEVNULL)
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 3:
            if parts[2].startswith("__ksymtab_"):
                syms.add(parts[2].removeprefix("__ksymtab_"))
            elif parts[1] in ("T", "D", "R", "B"):
                syms.add(parts[2])
    return syms


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("build_symvers", type=Path, help="Path to build dir or vmlinux.symvers/Module.symvers")
    ap.add_argument(
        "--ref-boot",
        type=Path,
        default=ROOT / "firmware-analysis" / "extracted" / "kernel-data" / "boot" / "Module.symvers",
    )
    ap.add_argument(
        "--ref-debug",
        type=Path,
        default=ROOT / "firmware-analysis" / "extracted" / "kernel-data" / "boot-debug" / "Module.symvers",
    )
    ap.add_argument(
        "--vendor-dirs",
        nargs="*",
        type=Path,
        default=[
            ROOT / "firmware-analysis" / "extracted" / "vendor_ramdisk00" / "lib" / "modules",
            ROOT / "firmware-analysis" / "extracted" / "vendor_dlkm" / "lib" / "modules",
        ],
    )
    ap.add_argument(
        "--extra-export-dirs",
        nargs="*",
        type=Path,
        default=[
            ROOT / "firmware-analysis" / "extracted" / "system_dlkm" / "lib" / "modules",
        ],
    )
    args = ap.parse_args()

    ours = read_symvers(args.build_symvers)
    print(f"Target build exports: {len(ours)} symbols")

    for label, ref_path in [("stock boot.img", args.ref_boot), ("stock boot-debug.img", args.ref_debug)]:
        if not ref_path.exists():
            print(f"[SKIP] missing reference {ref_path}")
            continue
        ref = read_symvers(ref_path)
        common = [s for s in ref if s in ours]
        diff = sorted(s for s in common if ref[s][0] != ours[s][0])
        removed = sorted(s for s in ref if s not in ours)
        added = sorted(s for s in ours if s not in ref)
        print(
            f"\n=== Compare vs {label} ({len(ref)} exports) ===\n"
            f"  common={len(common)}  crc_mismatch={len(diff)}  removed={len(removed)}  added={len(added)}"
        )
        for s in diff[:20]:
            print(f"  CRC_DIFF  {s:<45s} ref={ref[s][0]:08x} build={ours[s][0]:08x}")
        for s in removed[:20]:
            print(f"  REMOVED   {s}")

    vendor_exports = collect_vendor_exports([*args.vendor_dirs, *args.extra_export_dirs])
    broken_mods: list[tuple[str, str, str]] = []
    checked = 0
    for d in args.vendor_dirs:
        if not d.exists():
            continue
        for ko in sorted(d.rglob("*.ko")):
            checked += 1
            for sym, crc in ko_imports(ko).items():
                if sym in ours:
                    if ours[sym][0] != crc:
                        broken_mods.append((ko.name, sym, f"CRC_MISMATCH build={ours[sym][0]:08x} ko={crc:08x}"))
                elif sym not in vendor_exports:
                    broken_mods.append((ko.name, sym, "MISSING_EXPORT"))

    print(f"\n=== Vendor Module __versions Check ({checked} .ko modules) ===")
    print(f"  broken/mismatched imports: {len(broken_mods)}")
    for m, s, why in broken_mods[:30]:
        print(f"  FAIL  {m:<32s} {s:<40s} {why}")

    return 1 if broken_mods else 0


if __name__ == "__main__":
    raise SystemExit(main())
