#!/usr/bin/env python3
"""
Stage 15B-B: Audit the 11 priority TB330FU hardware drivers against
build/tb330fu-kernel/vmlinux.symvers and extracted stock firmware modules.
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SYMVERS = ROOT / "build/tb330fu-kernel/vmlinux.symvers"
VRAM = ROOT / "firmware-analysis/extracted/vendor_ramdisk00/lib/modules"
VDLKM = ROOT / "firmware-analysis/extracted/vendor_dlkm/lib/modules"
SDLKM = ROOT / "firmware-analysis/extracted/system_dlkm/lib/modules"
FW_DIR = ROOT / "firmware-analysis/extracted/vendor/firmware/firmware"

PRIORITY = [
    ("mtk-mmc.ko", "eMMC / SD controller", []),
    ("musb_hdrc.ko", "USB-C OTG / UDC controller", []),
    ("mediatek-drm.ko", "MediaTek DRM/KMS display", []),
    ("nvt_36523n.ko", "Novatek NVT36523N touchscreen", ["novatek_ts_fw.bin", "novatek_ts_mp.bin"]),
    ("wlan_drv_gen4m_6768.ko", "CONNSYS Wi-Fi", ["WIFI_RAM_CODE_soc1_0_1a_1.bin", "wifi.cfg"]),
    ("bt_drv_connac1x.ko", "CONNSYS Bluetooth", ["soc1_0_ram_bt_1a_1_hdr.bin", "BT_FW.cfg"]),
    ("snd-soc-mt6768-afe.ko", "MT6768 AFE audio", []),
    ("mtk-pmic-wrap.ko", "PMIC wrapper bus", []),
    ("mt6358_battery.ko", "MT6358 fuel gauge / battery", []),
    ("mt6370-charger.ko", "MT6370 USB-C charger", []),
    ("mali_kbase_mt6768_r49.ko", "Mali-G52 MC2 vendor GPU", []),
]

symvers = {}
for line in SYMVERS.read_text().splitlines():
    parts = line.split("\t")
    if len(parts) >= 2:
        symvers[parts[1]] = int(parts[0], 16)

# Also index vendor module exports
mod_exports = {}
for d in (VRAM, VDLKM, SDLKM):
    for ko in d.glob("*.ko"):
        out = subprocess.check_output(["nm", "-P", str(ko)], text=True, stderr=subprocess.DEVNULL)
        for line in out.splitlines():
            cols = line.split()
            if len(cols) >= 2 and cols[0].startswith("__crc_"):
                mod_exports[cols[0][6:]] = True

print(f"Loaded {len(symvers)} kernel exports + {len(mod_exports)} module exports")
failed = 0
for mod_name, role, fw_list in PRIORITY:
    locs = [d.parent.parent.name for d in (VRAM, VDLKM) if (d / mod_name).exists()]
    ko_path = (VRAM / mod_name) if (VRAM / mod_name).exists() else (VDLKM / mod_name)
    if not ko_path.exists():
        print(f"[FAIL] {mod_name}: missing!")
        failed += 1
        continue
    vermagic = subprocess.check_output(["modinfo", "-F", "vermagic", str(ko_path)], text=True).strip()
    vers = subprocess.check_output(["modprobe", "--dump-modversions", str(ko_path)], text=True).splitlines()
    bad = 0
    for vline in vers:
        crc_s, sym = vline.split("\t")
        crc = int(crc_s, 16)
        if sym in symvers:
            if symvers[sym] != crc:
                bad += 1
        elif sym not in mod_exports:
            bad += 1
    fw_ok = all((FW_DIR / f).exists() for f in fw_list)
    status = "PASS" if (bad == 0 and fw_ok) else "FAIL"
    if status == "FAIL":
        failed += 1
    print(f"[{status}] {mod_name:<26} locs={','.join(locs):<24} imports={len(vers):3d} bad={bad} fw_ok={fw_ok} | {role}")
    print(f"       vermagic: {vermagic}")

sys.exit(1 if failed else 0)
