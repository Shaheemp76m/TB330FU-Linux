#!/usr/bin/env python3
"""Read-only DTS/DTBO parser & hardware node extractor for TB330FU stock DTB and DTBO overlay."""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXTRACTED = ROOT / "firmware-analysis" / "extracted"
INVENTORY = ROOT / "firmware-analysis" / "inventory"

SOURCES = [
    ("vendor_boot_dtb", EXTRACTED / "vendor_boot" / "dtb.dts"),
    ("dtbo_overlay_0", EXTRACTED / "dtbo" / "overlay_0.dts"),
]

INTEREST_PROPS = (
    "compatible",
    "model",
    "status",
    "reg",
    "interrupts",
    "clocks",
    "clock-names",
    "resets",
    "reset-names",
    "power-domains",
    "pinctrl-names",
    "dr_mode",
    "maximum-speed",
    "bus-width",
    "max-frequency",
    "operating-points-v2",
    "firmware-name",
    "bootargs",
)


def parse_dts_nodes(text: str, source_name: str) -> list[dict]:
    nodes: list[dict] = []
    stack: list[dict] = []
    cur_props: dict[str, object] = {}

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("//") or line.startswith("/*") or line.startswith("/dts-v1/") or line.startswith("/plugin/"):
            continue
        if line.endswith("{"):
            name = line[:-1].strip()
            path = "/" if name == "/" else ("/" + "/".join([s["name"] for s in stack if s["name"] != "/"] + [name]))
            node = {"source": source_name, "name": name, "path": path, "props": {}}
            stack.append(node)
        elif line == "};":
            if stack:
                finished = stack.pop()
                props = finished["props"]
                has_interest = any(k in props for k in ("compatible", "model", "bootargs", "device_type")) or any(
                    k.endswith("-supply") or "gpio" in k for k in props
                )
                if has_interest or finished["path"] in ("/", "/cpus", "/memory", "/chosen", "/reserved-memory"):
                    nodes.append(finished)
        elif stack:
            cur_props = stack[-1]["props"]
            if "=" in line:
                k, v = line.split("=", 1)
                k = k.strip()
                v = v.rstrip(";").strip()
                if k == "compatible":
                    compats = re.findall(r'"([^"]+)"', v)
                    cur_props[k] = compats if compats else [v]
                elif k in INTEREST_PROPS or k.endswith("-supply") or "gpio" in k or k.startswith("pinctrl-"):
                    cur_props[k] = v[:240]
            elif line.endswith(";"):
                k = line[:-1].strip()
                if k in ("mmc-hs400-1_8v", "mmc-hs200-1_8v", "mmc-ddr-1_8v", "no-sdio", "no-sd", "no-mmc", "cap-sd-highspeed", "cap-mmc-highspeed"):
                    cur_props[k] = True
    return nodes


def classify_node(path: str, props: dict) -> str:
    s = f"{path} {' '.join(props.get('compatible', []))}".lower()
    if any(k in s for k in ("arm,armv8", "arm,cortex", "gic-", "timer", "psci", "memory", "reserved-memory")) or path in ("/", "/cpus", "/chosen"):
        return "SoC and CPU"
    if any(k in s for k in ("clock", "clkbuf", "topckgen", "apmixed", "infracfg", "pinctrl", "scpsys", "power-domain", "reset", "iommu", "smi")):
        return "Clocks / Pinctrl / Power Domains"
    if any(k in s for k in ("mali", "gpu", "gpufreq")):
        return "GPU (Mali-G52 MC2)"
    if any(k in s for k in ("disp", "drm", "ovl", "rdma", "wdma", "dsi", "mipi_tx", "lcm", "hx83102j", "nt36523n", "ktz8866", "tps65132", "backlight", "pwm-leds")):
        return "Display and Backlight"
    if any(k in s for k in ("touch", "himax", "novatek", "goodix", "hid-over-i2c", "keypad", "gpio-keys", "accdet")):
        return "Touchscreen and Input"
    if any(k in s for k in ("audio", "afe", "snd", "aw883xx", "smartpa", "codec", "mt6358-sound", "adsp")):
        return "Audio"
    if any(k in s for k in ("mmc", "msdc", "ufshci")):
        return "Storage (eMMC / SD)"
    if any(k in s for k in ("wlan", "wifi", "wmt", "bt", "conn", "mt66", "fm", "gps")):
        return "Wireless (Wi-Fi / BT / CONNSYS)"
    if any(k in s for k in ("usb", "musb", "mtu3", "ssusb", "type_c", "tcpc", "phy-mtk")):
        return "USB-C and PHY"
    if any(k in s for k in ("pmic", "mt6358", "mt6370", "charger", "battery", "gauge", "thermal", "cpufreq", "dvfsrc", "regulator", "subpmic", "wdt")):
        return "Power / PMIC / Thermal"
    if any(k in s for k in ("cam", "seninf", "imgsensor", "flashlight", "scp", "sspm", "sensor")):
        return "Cameras and Sensors"
    return "Other SoC / Bus"


def main() -> None:
    INVENTORY.mkdir(parents=True, exist_ok=True)
    all_nodes: list[dict] = []
    for src_name, path in SOURCES:
        if not path.exists():
            continue
        nodes = parse_dts_nodes(path.read_text(errors="replace"), src_name)
        for n in nodes:
            n["subsystem"] = classify_node(n["path"], n["props"])
        all_nodes.extend(nodes)

    (INVENTORY / "device-tree-nodes.json").write_text(json.dumps(all_nodes, indent=2) + "\n")
    from collections import Counter
    print(f"Total parsed DT/DTBO nodes of interest: {len(all_nodes)}")
    print("Subsystems:", dict(Counter(n["subsystem"] for n in all_nodes)))


if __name__ == "__main__":
    main()
