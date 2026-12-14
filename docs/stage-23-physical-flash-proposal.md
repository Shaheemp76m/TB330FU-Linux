# Stage 23 — Physical Testing Proposal (DRAFT / DO NOT EXECUTE WITHOUT APPROVAL)

**Status:** **NOT APPROVED / HOST-SIDE RECONSTRUCTION IN PROGRESS**
**Purpose:** Template and pre-authorization record required before any future physical tablet write after host-side GKI-parity QEMU validation completes.

---

## 1. Current Tablet & Backup State

- **Device:** Lenovo Tab M11 Wi-Fi (`TB330FU`, `barley_row_wifi`), bootloader unlocked (`seccfg`), active slot `_a`, currently running recovered **stock Android 15** (`ZUI 17.0.502`).
- **Original 13 BROM Backups (`build/mtkclient-backups/`):** `13/13 OK` verified against `SHA256SUMS`.
  - `boot_a.bin`: `33,554,432` B (`307712f01e782f53c1ccb815ad3d34a32e39b47a548c7a845ea2d236326b1325`)
  - `vendor_boot_a.bin`: `67,108,864` B (`c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8`)
  - `vbmeta_a.bin`: `8,388,608` B (`ee7b4498...`)

---

## 2. Proposed Minimal Boot Target (Host Validation Complete — Awaiting Explicit Approval)

No partition write is authorized unless you explicitly approve the commands below. This Milestone B test uses stock `boot-debug.img` (`6.6.118-android15-8-g0393b5aebcd1-4k`, `16,163` exports) and our reconstructed `vendor_boot_a` with `tb330fu.diag_hold=1` (or normal boot) to prove early module loading + `expdb` logging on `mmcblk0p6` **before** modifying `userdata`:

| Field | Verified Artifact Details |
|---|---|
| **Target partition 1** | `boot_a` (`0x2000000` / `32 MiB`) — `firmware-analysis/working-copies/boot-debug.img` (`33,554,432` B, `SHA-256: 71326ba9f7e0b5d2638558c96fb11f0b627cef8fdffa1b55ec6f1e2223552192`) |
| **Target partition 2** | `vendor_boot_a` (`0x4000000` / `64 MiB`) — `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`67,108,864` B, `SHA-256: 98474888c6910d5ed8cdffe8c7f473f7029130baef5610b82f156ef2bbfee120`) |
| **Target partition 3 (check only)** | `vbmeta_a` — ensure AVB verification disabled (`--disable-verity --disable-verification` on `build/mtkclient-backups/vbmeta_a.bin` if currently enforced, since stock `boot-debug` + modified `vendor_boot` are flashed) |
| **Untouched partitions** | `userdata` (Android user data kept untouched for this Milestone B check), slot `_b`, `lk_a/b`, `dtbo_a/b`, `tee`, `gz`, `seccfg`, `nvram`, `nvdata`, `persist`, `proinfo` |

---

## 3. Pre-Flash Checks Required Before Any Approval

1. `sha256sum -c build/mtkclient-backups/SHA256SUMS` → `13/13 OK`.
2. `fastboot getvar product` = `barley_row_wifi`, `unlocked` = `yes`, `current-slot` = `a`, `is-userspace` = `no`.
3. `partition-size:boot_a` = `0x2000000`, `partition-size:vendor_boot_a` = `0x4000000`.
4. Static `loadsim` = `0` errors; `vendor_boot` v4 unpack validation = `VERIFIED`; `no-devtmpfs` GKI-parity QEMU boot = `VERIFIED`.

---

## 4. Expected Boot Behavior, Failure Detection & Rollback

- **Expected Behavior (Milestone B):** `lk → kernel → /tb330fu-init → /etc/stage1.sh` loads verified module closure, activates `tb330fu_blklog.ko` on `mmcblk0p6` (`expdb` `0x1120000`), logs storage/provider bindings, and holds PID 1 cleanly (with `mtk_wdt.ko` preventing premature reset).
- **Failure Condition:** Immediate reboot (< 25 s) or empty `expdb` window (`0x1120000..0x1200000`).
- **Exact Rollback Commands (Fastboot):**
  ```bash
  fastboot flash boot_a build/mtkclient-backups/boot_a.bin
  fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
  fastboot reboot
  ```
- **BROM Fallback:** See `docs/ANDROID-RECOVERY.md`.
