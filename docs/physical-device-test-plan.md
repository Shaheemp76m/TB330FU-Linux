# TB330FU-Linux Physical Device Test Plan (Stage 15B)

**Status:** `VERIFIED FROM LIVE ANDROID ADB` (Phase A) / `BLOCKED` on flashing until Level 4 recovery & unlock are verified

| Phase | Scope | Bootloader State | Destructive? | Status |
|---|---|---|---|---|
| **A. Wireless ADB & USB-C Peripheral Recon** | Display, `nvt_36523n` touch, `lenovo-stylus`, buttons, battery, `musb-hdrc`, USB-C OTG peripherals | Locked (`ro.boot.flash.locked=1`) | **NO** | `VERIFIED FROM LIVE ANDROID ADB` (USB-C physical cable test ready) |
| **B. Read-Only Bootloader & Recovery Check** | Windows **Lenovo Software Fix** detection + `fastboot getvar all` | Locked | **NO** | `NOT TESTED` (requires Windows PC + explicit approval) |
| **C. Native Linux Bring-Up (USB-C SSH)** | Boot `boot.img` + `vendor_boot` (`stage1`), `musb-hdrc` NCM `192.168.7.2`, `tb330fu-hwtest --level native` | Unlocked (`fastboot` / `userdata` `ext4`) | **YES** (wipes Android `userdata`) | `BLOCKED` until Phase B passes & explicit approval |
| **D. Display, Touch, Wi-Fi/BT & Audio** | `mediatek-drm`, `nvt_36523n`, `mali_kbase`/`panfrost`, `wlan_drv_gen4m_6768`, `aw883xx` | Unlocked | Same as Phase C | `NOT TESTED ON PHYSICAL LINUX` |
