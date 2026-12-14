# Recovering Lenovo Tab M11 (TB330FU) to Stock Android

This guide explains how to restore your Lenovo Tab M11 TB330FU Wi-Fi (`barley_row_wifi`, `ZUI 17.0.502`) to stock Android using the verified original partition backups in `build/mtkclient-backups/`.

> **Important:** Never modify, move, or delete the original backups in `build/mtkclient-backups/` or the immutable `firmware/` directory.

---

## 1. Prerequisites

1. **Enter Fastboot mode** on the tablet:
   - Power off the tablet (or hold **Power** for ~15 s if it is bootlooping).
   - Hold **Power + Volume Down** until the Fastboot screen appears.
   - Connect the USB-C cable to the PC.
2. **Verify Fastboot connection and slot:**
   ```bash
   fastboot devices
   fastboot getvar product        # Expected: barley_row_wifi
   fastboot getvar current-slot   # Expected: a
   fastboot getvar unlocked       # Expected: yes
   ```

---

## 2. Verify Original Backup Checksums

Before flashing, confirm your backups are intact:

```bash
sha256sum \
  build/mtkclient-backups/vendor_boot_a.bin \
  build/mtkclient-backups/boot_a.bin \
  build/mtkclient-backups/vbmeta_a.bin
```

Expected SHA-256:
- `vendor_boot_a.bin`: `c6020f151fd34727e67440fbbd10f720a93ecebca93780ce20ed164a082137e8`

---

## 3. Recovery Option A — Only `vendor_boot_a` Was Modified (Fastest)

If only `vendor_boot_a` was flashed (and `boot_a`, `vbmeta_a`, and `userdata` are still stock):

```bash
fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
fastboot reboot
```

---

## 4. Recovery Option B — Full Boot-Chain Restore (`vbmeta_a` + `boot_a` + `vendor_boot_a`)

If `boot_a` or `vbmeta_a` were also modified:

```bash
fastboot flash vbmeta_a build/mtkclient-backups/vbmeta_a.bin
fastboot flash boot_a build/mtkclient-backups/boot_a.bin
fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
fastboot reboot
```

### If Android still fails to boot (or `userdata` was replaced with Linux ext4)

Stock Android expects an encrypted F2FS `userdata` partition. If `userdata` was overwritten with ext4, erase `userdata` and `metadata` so Android recreates them on first boot (**this wipes all user data**):

```bash
fastboot erase userdata
fastboot erase metadata
fastboot reboot
```

---

## 5. Recovery Option C — If Fastboot Is Unreachable (BROM Mode Fallback)

If the tablet cannot enter Fastboot, use `mtkclient` in **BROM mode** (`0e8d:0003`):

1. Power off the tablet completely (hold **Power** ~15 s).
2. Hold **Volume Up + Volume Down** simultaneously while plugging in the USB-C cable, then release after ~3 s.
3. Restore the boot-chain partitions:
   ```bash
   tools/mtkclient-venv/bin/python tools/mtkclient/mtk.py w \
     vbmeta_a,boot_a,vendor_boot_a \
     build/mtkclient-backups/vbmeta_a.bin,build/mtkclient-backups/boot_a.bin,build/mtkclient-backups/vendor_boot_a.bin
   ```
4. Hold **Power** for ~15 s to reboot into Android.
