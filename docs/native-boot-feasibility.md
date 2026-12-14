# TB330FU Native Boot Feasibility & Testing Routes (Stage 15B-F)

**Status:** `VERIFIED` (bootloader locked `ro.boot.flash.locked=1`) / `NOT TESTED ON PHYSICAL DEVICE`

| Route | Required Bootloader State | Partition Changes | Data-Loss Risk | Feasibility / Evidence |
|---|---|---|---|---|
| **1. QEMU `virt`** | N/A | None | None | `VERIFIED IN QEMU` (`systemd`, `stage1`, `pacman`, `sshd`) |
| **2. Wireless ADB + USB-C Peripheral Tests** | Locked | None | None | `VERIFIED FROM LIVE ANDROID ADB` |
| **3. Temporary `fastboot boot`** | **Unlocked** | None | None | `UNKNOWN` — `lk` may reject `fastboot boot` on v4 split `vendor_boot`; `NOT TESTED` |
| **4. Recovery-based / Slot `_b` test** | **Unlocked** | `boot_b` + `vendor_boot_b` | Unlock wipes `userdata` | `BLOCKED` (locked; `fastboot flashing unlock` reported unsupported without `sn.img`) |
| **5. Full Android Replacement (`userdata` `ext4`)** | **Unlocked** | `boot`, `vendor_boot` `frag[2]`, `userdata` | Wipes Android `/data` | **Target final architecture** (`NO-GO` until Level 4 recovery & unlock verified) |
