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

## 2. Proposed Minimal Boot Target (On-Screen Console Diagnostics — Awaiting Explicit Approval)

No partition write is authorized unless you explicitly approve the command below. Because `vbmeta_a` (disabled verification) and `boot_a` (`boot-debug.img`) were already flashed in Milestone B and held cleanly at the Lenovo logo without rebooting, this update ONLY reflashes `vendor_boot_a` to add live on-screen kernel/stage1 console rendering (`tb330fu_ovl.ko` + `tb330fu_con.ko` calibrated to `ZUI 17.0.502` `fb_base=0x7bce0000`, `pitch=4864`) and per-module/MMC binding diagnostics:

| Field | Verified Artifact Details |
|---|---|
| **Target partition** | `vendor_boot_a` (`0x4000000` / `64 MiB`) — `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (`67,108,864` B, `SHA-256: c3dcdc653609dbfa471cede8a96a8af8ec1d437ad23b1243fd9b6731a2ea42ed`) |
| **Already flashed (DO NOT TOUCH)** | `boot_a` (`boot-debug.img`), `vbmeta_a` (`--disable-verity --disable-verification`) |
| **Untouched partitions** | `userdata` (Android encrypted F2FS kept untouched; `stage1.sh` now strictly requires `TYPE="ext4"` before touching any block device), slot `_b`, `lk_a/b`, `dtbo_a/b`, `tee`, `gz`, `seccfg`, `nvram`, `nvdata`, `persist`, `proinfo` |

---

## 3. Pre-Flash Checks Required Before Any Approval

1. `sha256sum -c build/mtkclient-backups/SHA256SUMS` → `13/13 OK`.
2. `fastboot getvar product` = `barley_row_wifi`, `unlocked` = `yes`, `current-slot` = `a`, `is-userspace` = `no`.
3. `partition-size:boot_a` = `0x2000000`, `partition-size:vendor_boot_a` = `0x4000000`.
4. Static `loadsim` = `0` errors; `vendor_boot` v4 unpack validation = `VERIFIED`; `no-devtmpfs` GKI-parity QEMU boot = `VERIFIED`.

---

## 4. Expected Boot Behavior, Failure Detection & Rollback

- **Expected Behavior (Milestone B + Screen Console):** `lk → kernel → /tb330fu-init → /etc/stage1.sh` mounts `/proc`, `/sys`, `/dev`, loads `tb330fu_ovl.ko` (`fb_base=0x7bce0000`, `pitch=4864`) + `tb330fu_con.ko`, replaces the static Lenovo logo with the live Tux + scrolling kernel/`stage1` console on screen, logs every early module + `11230000.mmc` driver/deferred-probe state, and halts safely in PID 1 without modifying Android `userdata`.
- **Failure Condition:** Immediate reboot (< 25 s), black screen, or frozen Lenovo logo with zero text overlay.
- **Proposed Single-Partition Command (After Approval):**
  ```bash
  fastboot flash vendor_boot_a firmware-analysis/generated/vendor_boot-tb330fu-linux.img
  fastboot reboot
  ```
- **Exact Rollback Commands (Fastboot):**
  ```bash
  fastboot flash boot_a build/mtkclient-backups/boot_a.bin
  fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
  fastboot reboot
  ```
- **BROM Fallback:** See `docs/ANDROID-RECOVERY.md`.
