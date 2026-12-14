# Stage 23 — Minimal Flash Proposal (`vendor_boot_a` ONLY)

- **Target Partition:** `vendor_boot_a` (active slot `a`, `64 MiB` = `0x4000000`)
- **Image Path:** `firmware-analysis/generated/vendor_boot-tb330fu-linux.img` (to be rebuilt after removing `mrdump.ko`, `ufs-mediatek-dbg.ko`, `ufs-mediatek-mod.ko`, and `mcDrvModule.ko` from `boot/stage1.sh`)
- **Image Size:** `67,108,864` bytes (`64 MiB`, padded)
- **Current Device State:** Primary bootloader Fastboot (`HA285WWZ`, `barley_row_wifi`, `unlocked: yes`, `current-slot: a`, `is-userspace: no`, `battery-voltage: 4118mV`)
- **Why Necessary:** Sleep test (`5a608a43...`) proved `lk → kernel → /tb330fu-init` boots cleanly; removing the crashing `.ko` modules (`mrdump`, `ufs-mediatek-*`, `mcDrvModule`) allows `stage1` to reach `tb330fu_blklog.ko` and `setup_early_usb_ncm()`.
- **Untouched Partitions:** `boot_a`, `vbmeta_a`, `userdata`, slot `_b`, `lk`, `seccfg`, `nvram`, `nvdata`, and all 13 backups in `build/mtkclient-backups/`.
- **Expected Boot Behaviour & Success Criteria:** Tablet stays up without immediate boot-loop; host `lsusb` detects `0x1d6b:0x0104` (`192.168.7.2:8080` serving `boot.log` + `dmesg.txt`), or `expdb` captures `TB330LG1` kmsg snapshot.
- **Rollback Plan:**
  ```bash
  fastboot flash vendor_boot_a build/mtkclient-backups/vendor_boot_a.bin
  fastboot reboot
  ```
- **Status:** **AWAITING EXPLICIT USER APPROVAL.** Do not execute until approved.
