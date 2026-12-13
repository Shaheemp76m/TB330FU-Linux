#!/usr/bin/env python3
"""Read-only deep analyzer for TB330FU stock kernel modules across vendor_ramdisk00, vendor_dlkm, and system_dlkm."""

from __future__ import annotations

import csv
import hashlib
import json
import os
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXTRACTED = ROOT / "firmware-analysis" / "extracted"
INVENTORY = ROOT / "firmware-analysis" / "inventory"
REPORTS = ROOT / "firmware-analysis" / "reports"
KSRC = ROOT / "upstream" / "kernel-common"

SETS = [
    ("vendor_ramdisk00", EXTRACTED / "vendor_ramdisk00" / "lib" / "modules"),
    ("vendor_dlkm", EXTRACTED / "vendor_dlkm" / "lib" / "modules"),
    ("system_dlkm", EXTRACTED / "system_dlkm" / "lib" / "modules"),
]


def run_cmd(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_modinfo(ko: Path) -> dict:
    raw = subprocess.check_output(["modinfo", "-0", str(ko)])
    info: dict[str, object] = {
        "alias": [],
        "dt_compatibles": [],
        "firmware": [],
        "depends": [],
        "softdep": [],
        "parm": [],
    }
    for entry in raw.split(b"\0"):
        if not entry or b"=" not in entry:
            continue
        k, v = entry.split(b"=", 1)
        ks = k.decode("utf-8", errors="replace")
        vs = v.decode("utf-8", errors="replace")
        if ks == "alias":
            info["alias"].append(vs)  # type: ignore[union-attr]
            if vs.startswith("of:"):
                m = re.search(r"C([^C*]+)", vs)
                if m:
                    compat = m.group(1)
                    if compat not in info["dt_compatibles"]:  # type: ignore[operator]
                        info["dt_compatibles"].append(compat)  # type: ignore[union-attr]
        elif ks in ("firmware", "parm"):
            info[ks].append(vs)  # type: ignore[union-attr]
        elif ks == "depends":
            for d in vs.split(","):
                d = d.strip()
                if d:
                    info["depends"].append(d)  # type: ignore[union-attr]
        elif ks == "softdep":
            info["softdep"].append(vs)  # type: ignore[union-attr]
        else:
            info[ks] = vs
    return info


def parse_modversions(ko: Path) -> list[dict[str, str]]:
    try:
        out = run_cmd(["modprobe", "--dump-modversions", str(ko)])
    except subprocess.CalledProcessError:
        return []
    syms = []
    for line in out.splitlines():
        parts = line.split(None, 1)
        if len(parts) == 2:
            syms.append({"crc": parts[0], "symbol": parts[1]})
    return syms


def parse_exported_symbols(ko: Path) -> list[str]:
    try:
        out = run_cmd(["llvm-nm", "--defined-only", "-g", str(ko)])
    except subprocess.CalledProcessError:
        return []
    exports = []
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[1] in ("T", "D", "R", "B") and not parts[2].startswith("__"):
            if parts[2] not in ("init_module", "cleanup_module"):
                exports.append(parts[2])
        elif len(parts) >= 3 and parts[2].startswith("__ksymtab_"):
            exports.append(parts[2].removeprefix("__ksymtab_"))
    return sorted(set(exports))


def classify_module(fname: str, desc: str, exports: list[str], compat: list[str], part: str) -> str:
    s = f"{fname} {desc} {' '.join(compat)}".lower()
    if part == "system_dlkm":
        return "GKI Core / Virtualization / Networking"
    if any(k in s for k in ("mmc", "cqhci", "ufs", "rpmb", "blocktag", "dm-", "f2fs", "erofs", "bootprof", "pidmap", "zram")):
        return "Boot and storage"
    if any(k in s for k in ("mali", "drm", "disp", "panel", "lcm", "aal", "gamma", "dither", "c3d", "pq", "pwm-mtk", "leds-mtk", "backlight", "cmdq", "mdp", "mml", "ovl", "rdma", "wdma", "dsi", "mipi_tx", "mtk_sync", "ged", "gpufreq", "gpu_bm")):
        return "Display and graphics"
    if any(k in s for k in ("usb", "musb", "xhci", "mtu3", "extcon-mtk-usb", "typec", "tcpc", "pd_", "rt1711", "mt6360", "usbnet")):
        return "USB"
    if any(k in s for k in ("touch", "goodix", "focal", "novatek", "hx83", "ilitek", "ft", "gt9", "input", "gpio-keys", "kpd", "accdet", "hid")):
        return "Input"
    if any(k in s for k in ("snd", "audio", "alsa", "adsp", "scp_audio", "tas", "aw8", "tfa", "fs1", "rt55", "mt6358-accdet", "afe", "mtk-afe")):
        return "Audio"
    if any(k in s for k in ("wlan", "wifi", "wmt", "conn", "bt", "bluetooth", "fm", "gps", "mt66", "conninfra", "connfem", "connsys")):
        return "Wireless"
    if any(k in s for k in ("charger", "battery", "pmic", "mt6358", "mt6370", "sc8989", "sgm415", "upm69", "sy697", "gauge", "thermal", "lbat", "lvsys", "bp_thl", "scp", "sspm", "spm", "power", "dvfsrc", "cpufreq", "eem", "regulator", "subpmic")):
        return "Power and sensors"
    if any(k in s for k in ("sensor", "hf_manager", "accel", "gyro", "als", "sar", "sx93", "stk", "lsm", "icm", "bmi", "akm")):
        return "Power and sensors"
    if any(k in s for k in ("cam", "isp", "seninf", "imgsensor", "v4l2", "jpeg", "vdec", "venc", "mcodec", "fdvt", "rsc", "dpe")):
        return "Camera and media"
    if any(k in s for k in ("clk", "pinctrl", "i2c", "spi", "gpio", "scpsys", "timer-mediatek", "wdt", "emi", "dramc", "devapc", "device-apc", "dcm", "irq", "nvmem", "socinfo", "mtk-mbox", "mtk-ise", "pwrap", "syscon", "iommu", "smi", "apu", "slbc", "qos", "c2k", "ccci", "aee", "mrdump", "hang", "printk", "log_store", "dbg", "met")):
        return "MediaTek platform"
    if any(k in s for k in ("tee", "gz_", "trust", "ffa", "mtee", "key", "crypto")):
        return "Security / TEE / Hypervisor"
    return "Other"


DRIVER_COMPAT_INDEX: dict[str, str] = {}
DRIVER_FILE_INDEX: dict[str, str] = {}


def build_upstream_indexes() -> None:
    drivers = KSRC / "drivers"
    for p in drivers.rglob("*.[ch]"):
        DRIVER_FILE_INDEX.setdefault(p.stem.replace("_", "-"), str(p.relative_to(KSRC)))
    try:
        out = subprocess.check_output(
            ["grep", "-rnEo", r'"[a-z0-9-]+,[a-z0-9_-]+"', str(drivers)],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        for line in out.splitlines():
            parts = line.split(":", 2)
            if len(parts) == 3:
                fpath = Path(parts[0]).relative_to(KSRC)
                compat = parts[2].strip('"')
                DRIVER_COMPAT_INDEX.setdefault(compat, str(fpath))
    except subprocess.CalledProcessError:
        pass


def check_upstream_match(compat: list[str], name: str) -> str:
    for c in compat:
        if c in DRIVER_COMPAT_INDEX:
            return f"compat match ({c} in {DRIVER_COMPAT_INDEX[c]})"
    clean = name.replace("_", "-")
    if clean in DRIVER_FILE_INDEX:
        return f"source candidate ({DRIVER_FILE_INDEX[clean]})"
    return "vendor-specific / not found by name or DT compat in kernel-common/drivers/"


def load_list(path: Path) -> list[str]:
    if not path.exists():
        return []
    return [line.strip() for line in path.read_text().splitlines() if line.strip() and not line.strip().startswith("#")]


def main() -> None:
    INVENTORY.mkdir(parents=True, exist_ok=True)
    REPORTS.mkdir(parents=True, exist_ok=True)
    build_upstream_indexes()

    vr_load = load_list(EXTRACTED / "vendor_ramdisk00" / "lib" / "modules" / "modules.load")
    vr_rec_load = load_list(EXTRACTED / "vendor_ramdisk00" / "lib" / "modules" / "modules.load.recovery")
    vd_load = load_list(EXTRACTED / "vendor_dlkm" / "lib" / "modules" / "modules.load")

    all_records = []
    # Deduplicate upstream lookups by filename for speed
    upstream_cache: dict[str, str] = {}

    for part_name, mod_dir in SETS:
        kos = sorted(mod_dir.rglob("*.ko"))
        for ko in kos:
            fname = ko.name
            info = parse_modinfo(ko)
            imports = parse_modversions(ko)
            exports = parse_exported_symbols(ko)
            compats = info["dt_compatibles"]  # type: ignore[assignment]
            mname = str(info.get("name", ko.stem))
            desc = str(info.get("description", ""))
            cat = classify_module(fname, desc, exports, compats, part_name)

            if fname not in upstream_cache:
                upstream_cache[fname] = check_upstream_match(compats, mname)

            rec = {
                "partition": part_name,
                "filename": fname,
                "relpath": str(ko.relative_to(EXTRACTED)),
                "size_bytes": ko.stat().st_size,
                "sha256": sha256_file(ko),
                "module_name": mname,
                "description": desc,
                "author": str(info.get("author", "")),
                "license": str(info.get("license", "")),
                "version": str(info.get("version", "")),
                "vermagic": str(info.get("vermagic", "")),
                "signer": str(info.get("signer", "")),
                "depends": info["depends"],
                "softdep": info["softdep"],
                "firmware": info["firmware"],
                "dt_compatibles": compats,
                "alias_count": len(info["alias"]),  # type: ignore[arg-type]
                "imported_symbol_count": len(imports),
                "imported_symbols_sample": [s["symbol"] for s in imports[:15]],
                "exported_symbol_count": len(exports),
                "exported_symbols_sample": exports[:15],
                "in_vendor_ramdisk_load": fname in vr_load,
                "in_recovery_load": fname in vr_rec_load,
                "in_vendor_dlkm_load": fname in vd_load,
                "category": cat,
                "upstream_check": upstream_cache[fname],
                "status": "ANALYSED",
            }
            all_records.append(rec)

    # Save full JSON and CSV for all partitions + dedicated 171 vendor_ramdisk00 subset counts
    (INVENTORY / "kernel-modules.json").write_text(json.dumps(all_records, indent=2) + "\n")

    csv_fields = [
        "partition", "filename", "module_name", "category", "size_bytes", "license",
        "vermagic", "signer", "depends", "firmware", "dt_compatibles",
        "imported_symbol_count", "exported_symbol_count",
        "in_vendor_ramdisk_load", "in_recovery_load", "in_vendor_dlkm_load",
        "upstream_check", "description", "sha256",
    ]
    with (INVENTORY / "kernel-modules.csv").open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=csv_fields)
        w.writeheader()
        for r in all_records:
            row = {k: r[k] for k in csv_fields}
            for lk in ("depends", "firmware", "dt_compatibles"):
                row[lk] = ";".join(r[lk])
            w.writerow(row)

    by_part = defaultdict(list)
    for r in all_records:
        by_part[r["partition"]].append(r)

    print("Counts:", {k: len(v) for k, v in by_part.items()})
    for part_name, recs in by_part.items():
        cats = Counter(r["category"] for r in recs)
        print(f"Categories [{part_name}]:", dict(cats))


if __name__ == "__main__":
    main()
