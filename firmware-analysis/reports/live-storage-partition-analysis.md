# Live Storage & Partition Layout Analysis (Stage 15A)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (exact match to `docs/partition-map.md`)

- **eMMC (`mmcblk0`):** `54` partitions (`mmcblk0p1`–`p54`) + `mmcblk0boot0` (`preloader_a`) + `mmcblk0boot1` (`preloader_b`).
- **Confirmed A/B & Boot Partitions:** `lk_a/b` (`p27`/`p45`), `boot_a/b` (`p28`/`p46`), `vendor_boot_a/b` (`p29`/`p47`), `init_boot_a/b` (`p30`/`p48`), `dtbo_a/b` (`p31`/`p49`), `vbmeta_a/b` (`p8`/`p11`), `super` (`p51`), `userdata` (`p52`).
- **Dynamic Partitions & Encryption (`df -h` / `/proc/mounts`):** `super` maps `/`, `/system_ext`, `/vendor`, `/product`, `/vendor_dlkm`, `/system_dlkm`, `/odm_dlkm` via `dm-*` (`erofs`/`ext4`). `userdata` (`mmcblk0p52`) uses `f2fs` with Android `inlinecrypt` (`fileencryption=aes-256-xts:aes-256-cts:v2`) — confirming Arch Linux ARM **must** reformat `userdata` as standard `ext4` (or use microSD `mmcblk1p1`) rather than mounting Android's encrypted `userdata`.
- **Calibration/Factory Partitions (Never Erase):** `nvcfg` (`p16`), `nvdata` (`p17`), `nvram` (`p36`), `persist` (`p18`), `protect1` (`p19`), `protect2` (`p20`), `proinfo` (`p34`), `otp` (`p53`).
