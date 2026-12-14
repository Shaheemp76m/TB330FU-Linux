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

## 2. Proposed Minimal Boot Target (Pending Host Validation Completion)

No partition write is authorized now. Once host-side static `loadsim` verification and `no-devtmpfs` GKI-parity QEMU validation complete, the next minimal physical test proposal will target:

| Field | Value (To Be Populated From Verified Build Before Approval) |
|---|---|
| **Target partition 1** | `boot_a` (`0x2000000` / `32 MiB`) — verified copy `firmware-analysis/working-copies/boot-debug.img` (`33,554,432` B, `SHA-256: 71326ba9f7e0b5d2638558c96fb11f0b627cef8fdffa1b55ec6f1e2223552192`) OR keep stock `boot_a.bin` (`307712f0...`) |
| **Target partition 2** | `vendor_boot_a` (`0x4000000` / `64 MiB`) — reconstructed minimal `vendor_boot` v4 image (`67,108,864` B, SHA-256 computed & recorded at proposal time) |
| **Untouched partitions** | `vbmeta_a` (or verify `--disable-verity --disable-verification` state first), `userdata` (kept untouched until `blklog`/`hold_pid1`/console proves `stage1` reaches `p52` discovery), slot `_b`, `lk_a/b`, `dtbo_a/b`, `tee`, `gz`, `seccfg`, `nvram`, `nvdata`, `persist`, `proinfo` |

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
