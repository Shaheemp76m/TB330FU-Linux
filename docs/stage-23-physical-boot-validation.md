# Stage 23 — Stage 22 Audit & Conditional Physical `vendor_boot_a` Flash

**Date:** 2026-12-14  
**Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`, slot `a`, unlocked)  
**Image:** `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`28,987,392` B, SHA-256 `19adc4363d41077a028584a187469aaa452d1f5bb7eada1fcdbfc4b4bfebaacf`)

## Phase 1 & Phase 2 Results (`ALL PASS`)
- **Git HEAD:** `5cf3b69`
- **Image checks:** `VNDRBOOT` v4, `page_size=0x1000`, `rdinit=/tb330fu-init`, `cpuidle.off=1`, `lsm=bpf`, `tb330fu-init` + `etc/stage1.sh` present, `ldo_vdram2` `regulator-always-on`, `/mmc@11240000` `disabled`, SHA-256 `19adc436...` matched `build/release/SHA256SUMS`.
- **Backups:** `sha256sum -c build/mtkclient-backups/SHA256SUMS` (`13/13 OK`).
- **Fastboot preflight:** `product: barley_row_wifi`, `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `partition-size:vendor_boot_a: 4000000`, `battery-voltage: 4113mV`, `battery-soc-ok: yes`.

## Phase 3 & Phase 4 Results
- **Flash (`vendor_boot_a` ONLY):** `fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img` → `OKAY` (`1.184s`), `fastboot reboot` → `OKAY` (`0.053s`). `boot_a` (stock), `vbmeta_a` (stock), `userdata` (stock Android 15), and slot `_b` untouched.
- **Host USB check (25 s post-reboot):** `lsusb` and `ip -br link` show **no USB gadget enumerated** (`192.168.7.2:8080` unreachable).
- **Rollback status:** Not executed automatically. Ready if requested: `fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin && fastboot reboot`.
