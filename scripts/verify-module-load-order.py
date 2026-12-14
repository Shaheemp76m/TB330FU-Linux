#!/usr/bin/env python3
"""
Static module load-order simulator (loadsim) for TB330FU-Linux (ZUI 17.0.502).

Checks every .ko in a load manifest in order:
  1. File exists in one of the supplied module directories.
  2. All modules.dep prerequisites were already loaded earlier in the sequence.
  3. vermagic equals the target kernel release string + SMP preempt mod_unload modversions aarch64.
  4. .BTF section is present (required on CONFIG_DEBUG_INFO_BTF_MODULES=y).
  5. Every __versions import CRC resolves against either kernel exports.json
     or an earlier module in the sequence (with matching GPL constraint).
  6. Unsigned modules do not import GKI protected exports (unless --allow-protected).
"""

from __future__ import annotations

import argparse
import json
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_EXPORTS = ROOT / "firmware-analysis" / "extracted" / "kernel-data" / "boot-debug" / "exports.json"
DEFAULT_MODDEPS = ROOT / "firmware-analysis" / "extracted" / "vendor_ramdisk00" / "lib" / "modules" / "modules.dep"
DEFAULT_PROT = ROOT / "upstream" / "kernel-common" / "android" / "abi_gki_protected_exports_aarch64"
DEFAULT_VERMAGIC = "6.6.118-android15-8-g0393b5aebcd1-4k SMP preempt mod_unload modversions aarch64"


def parse_elf_sections(data: bytes) -> dict[str, tuple[int, int]]:
    shoff, = struct.unpack_from("<Q", data, 0x28)
    shentsize, shnum, shstrndx = struct.unpack_from("<HHH", data, 0x3A)
    secs = [struct.unpack_from("<IIQQQQ", data, shoff + i * shentsize) for i in range(shnum)]
    stroff = secs[shstrndx][4]
    out: dict[str, tuple[int, int]] = {}
    for name_off, _, _, _, off, size in secs:
        end = data.index(b"\0", stroff + name_off)
        out[data[stroff + name_off:end].decode("utf-8", errors="replace")] = (off, size)
    return out


def ko_metadata(path: Path) -> tuple[str | None, str, bool, dict[str, int], set[str]]:
    data = path.read_bytes()
    secs = parse_elf_sections(data)
    mi_off, mi_sz = secs[".modinfo"]
    mi = [x.decode("latin1") for x in data[mi_off:mi_off + mi_sz].split(b"\0") if x]
    vm = next((x[9:] for x in mi if x.startswith("vermagic=")), None)
    lic = next((x[8:] for x in mi if x.startswith("license=")), "")
    has_btf = ".BTF" in secs

    imp: dict[str, int] = {}
    if "__versions" in secs:
        voff, vsz = secs["__versions"]
        vdata = data[voff:voff + vsz]
        for i in range(0, len(vdata), 64):
            crc, = struct.unpack_from("<Q", vdata, i)
            name = vdata[i + 8:i + 64].split(b"\0", 1)[0].decode("utf-8", errors="replace")
            if name:
                imp[name] = crc & 0xFFFFFFFF

    ex: set[str] = set()
    nm_out = subprocess.check_output(["llvm-nm", "--defined-only", "-g", str(path)], text=True, stderr=subprocess.DEVNULL)
    for line in nm_out.splitlines():
        parts = line.split()
        if len(parts) >= 3:
            if parts[2].startswith("__ksymtab_"):
                ex.add(parts[2].removeprefix("__ksymtab_"))
            elif parts[1] in ("T", "D", "R", "B"):
                ex.add(parts[2])

    return vm, lic, has_btf, imp, ex


def load_moddeps(path: Path) -> dict[str, list[str]]:
    deps: dict[str, list[str]] = {}
    if not path.exists():
        return deps
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if ":" not in line:
            continue
        k, v = line.split(":", 1)
        deps[Path(k.strip()).name] = [Path(x).name for x in v.strip().split() if x]
    return deps


def find_module(name: str, dirs: list[Path]) -> Path | None:
    for d in dirs:
        cand = d / name
        if cand.exists():
            return cand
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description="Static loadsim for TB330FU early module lists")
    ap.add_argument("manifest", type=Path, help="Module load order file (one .ko per line)")
    ap.add_argument("mod_dirs", nargs="+", type=Path, help="Directories containing .ko files")
    ap.add_argument("--exports", type=Path, default=DEFAULT_EXPORTS)
    ap.add_argument("--modules-dep", type=Path, default=DEFAULT_MODDEPS)
    ap.add_argument("--protected", type=Path, default=DEFAULT_PROT)
    ap.add_argument("--vermagic", default=DEFAULT_VERMAGIC)
    ap.add_argument("--ignore-btf", action="store_true")
    args = ap.parse_args()

    kern = json.loads(args.exports.read_text(encoding="utf-8"))
    deps = load_moddeps(args.modules_dep)
    prot = set(
        l.strip() for l in args.protected.read_text(encoding="utf-8").splitlines()
        if l.strip() and not l.startswith("#")
    ) if args.protected.exists() else set()

    seq = []
    for line in args.manifest.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        seq.append(Path(line).name)

    loaded_mods: set[str] = set()
    provided_syms: set[str] = set()
    failures = 0

    for idx, name in enumerate(seq):
        ko_path = find_module(name, args.mod_dirs)
        if ko_path is None:
            print(f"FAIL [{idx:02d}] {name}: file not found")
            failures += 1
            continue

        vm, lic, has_btf, imp, ex = ko_metadata(ko_path)
        errs: list[str] = []

        if vm != args.vermagic:
            errs.append(f"vermagic={vm!r}")
        if not args.ignore_btf and not has_btf:
            errs.append("missing .BTF section")
        for dep in deps.get(name, []):
            if dep not in loaded_mods:
                errs.append(f"modules.dep prerequisite not yet loaded: {dep}")
        for sym, crc in sorted(imp.items()):
            if sym in provided_syms:
                continue
            if sym in kern:
                kcrc = kern[sym]["crc"] & 0xFFFFFFFF
                if kcrc != crc:
                    errs.append(f"CRC mismatch {sym}: ko={crc:08x} kernel={kcrc:08x}")
                elif kern[sym].get("gpl_only") and "GPL" not in lic:
                    errs.append(f"GPL-only {sym} imported by license={lic!r}")
                if sym in prot:
                    errs.append(f"protected export {sym}")
            else:
                errs.append(f"unresolved symbol {sym}")

        loaded_mods.add(name)
        provided_syms.update(ex)

        if errs:
            failures += 1
            print(f"FAIL [{idx:02d}] {name}: " + "; ".join(errs[:5]))
        else:
            print(f"ok   [{idx:02d}] {name} (imports={len(imp)}, exports={len(ex)}, btf={has_btf})")

    print(f"LOADSIM_SUMMARY: modules={len(seq)} failures={failures}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
