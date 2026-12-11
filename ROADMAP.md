# TB330FU-Linux — Terminal-First & Failure-Resilient Boot Roadmap

Status labels: `VERIFIED`, `IN PROGRESS`, `PROPOSED`, `NOT TESTED`, `BLOCKED`, `UNSUPPORTED`.
Evidence distinction: `SOURCE INSPECTED` ≠ `BUILD SUCCESSFUL` ≠ `QEMU BOOT SUCCESSFUL` ≠ `RECOVERY TEST SUCCESSFUL` ≠ `PHYSICAL DEVICE BOOT SUCCESSFUL` ≠ `HARDWARE FUNCTIONALITY VERIFIED`.

| Phase | Milestone | Status | Evidence / Notes |
|---|---|---|---|
| **Phase A** | Repository & architecture audit | `VERIFIED` | Audited `607f3f4`, `kernel/stock.config`, `clang-r510928`, `build/boot/*`, `build/userspace/tb330fu-devd` |
| **Phase B** | Reproducible kernel build (`6.6.118`) | `IN PROGRESS` | `modules_prepare` & `panfrost.ko` compile `VERIFIED` (`BUILD SUCCESSFUL`); full `Image` & `Module.symvers`/BTF `BLOCKED`/`NOT TESTED` |
| **Phase C** | Minimal ARM64 root filesystem | `IN PROGRESS` | Ubuntu `24.04.5` base + `tb330fu-devd`/`zram`/`usb-ncm` overlay `VERIFIED` in `qemu-aarch64`; `systemd` terminal rootfs `NOT TESTED` |
| **Phase D** | Initramfs & boot packaging | `VERIFIED` (host) | `boot/init`, static `busybox`, `stage1.sh`, `stage1.cpio.lz4` `VERIFIED`; `vendor_boot` v4 hardware repack `BLOCKED` |
| **Phase E** | Kernel-to-userspace integration | `IN PROGRESS` | `tb330fu-devd` & `stage1` `switch_root` implemented; live `systemd` handoff `NOT TESTED` |
| **Phase F** | Terminal-only QEMU boot | `VERIFIED` (QEMU) | `build/qemu-kernel/arch/arm64/boot/Image` (`5.1M`) + `stage1.cpio` + `ext4` rootfs `QEMU BOOT SUCCESSFUL` |
| **Phase G** | Diagnostic & emergency recovery (`stage1`) | `VERIFIED` (QEMU) | Boot-stage tracking, rootfs validation, and `RECOVERY MODE` menu `VERIFIED` in QEMU |
| **Phase H** | Failure injection & automated recovery tests | `VERIFIED` (QEMU) | `tests/qemu-boot-test.sh` passed all 5 scenarios (`ALL_QEMU_BOOT_AND_RECOVERY_TESTS: VERIFIED`) |
| **Phase I** | Device-specific hardware integration | `NOT TESTED` | Storage/eMMC, MT6768, display, touch, Wi-Fi, USB, battery, audio, BT, GPU, suspend |
| **Phase J** | Physical-device validation | `BLOCKED` | Requires `17.0.502_ST_261010` stock firmware backup + explicit user approval |
| **Phase K** | Wayland & graphical environment | `PROPOSED` | Deferred until terminal-only OS is validated |
| **Phase L** | Custom tablet interface & cyberdeck | `PROPOSED` | Deferred until Phase K |
