# Hardware Inventory — Lenovo Tab M11 (TB330FU)

**Status:** `VERIFIED` via ADB over Tailscale (`100.100.198.47:37781`) on 2026-12-10.

## Verified Hardware Profile

| Property | Value | Status |
|---|---|---|
| Manufacturer | `LENOVO` (`ro.product.manufacturer`) | `VERIFIED` |
| Product / Model | `TB330FU` (`ro.product.model`, `ro.product.device`) | `VERIFIED` |
| Board / Codename | `barley_row_wifi` (`ro.product.board`) | `VERIFIED` |
| Platform / Hardware | `mt6768` (`ro.board.platform`), `mt8786` (`ro.hardware`) | `VERIFIED` |
| CPU Architecture | `aarch64` (`uname -m` / `CPU implementer: 0x41`, `CPU part: 0xd05` Cortex-A55 cores observed in first 5 cores) | `VERIFIED` |
| RAM | `3905668 kB` (~`3.72 GiB` usable `MemTotal`, plus `2929244 kB` swap/zram) | `VERIFIED` |
| Userdata Storage (`/data`) | `45G` total, `20G` used, `25G` available (`44%` used, `/dev/block/dm-61` over `mmcblk0p52`) | `VERIFIED` |
| GPU | Mali-G52 MC2 (`13040000.mali`) | `UNVERIFIED` (not directly queried via root/sysfs yet) |
| Scalefusion MDM | Not installed | `UNVERIFIED` |

## Notes

- **SoC Identification:** `ro.board.platform` is `mt6768` and `ro.hardware` is `mt8786` (MediaTek MT6768 / MT8786 family, matching the `barley_row_wifi` board name used by both upstream TB330FU Linux ports).
- **Device Tree:** `/proc/device-tree/compatible` returned `Permission denied` from unprivileged `adb shell`.
