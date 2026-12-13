# TB330FU Kernel ABI Compatibility & Preservation Architecture (Phase 3B)

**Status:** `VERIFIED` (compiled `build/tb330fu-kernel/` `Image` + `vmlinux.symvers` offline CRC verification passed; `NOT TESTED ON PHYSICAL DEVICE`)  
**Target Kernel Source:** `upstream/kernel-common` (`6.6.118-android15-8`, commit `f9c84f40b6ba`)  
**Toolchain:** Android Clang `r510928` (`LLVM=1`, `LLVM_IAS=1`) + `pahole` v1.32

---

## 1. Strategic Architecture: Full Android Replacement

`TB330FU-Linux` targets **full Android replacement** on internal eMMC (`mmcblk0p52` `userdata` + `boot` / `vendor_boot`), using **Arch Linux ARM (`aarch64`)** + `systemd` PID 1 + `pacman`. MicroSD (`11240000.mmc`) and USB storage are reserved for temporary testing, recovery, and secondary storage—not permanent dual-boot complexity.

Even with full Android replacement, preserving the stock `6.6.118-android15-8` kernel ABI (`CONFIG_MODVERSIONS`, `CONFIG_CFI_CLANG`, `CONFIG_MODULE_SIG_PROTECT`) is critical because MediaTek hardware subsystems (touchscreen `himax_mmi.ko` / `nvt_36523n.ko`, Wi-Fi/CONNSYS `wmt_drv.ko` / `wlan_drv_gen4m_6768.ko`, ASoC audio `mt6768-mt6358.ko` / `snd-soc-aw883xx.ko`, display `mediatek-drm.ko`, PMIC/charging `mt6358_battery.ko` / `mt6370-charger.ko`, GPU DVFS `mtk_gpufreq_wrapper_legacy.ko`) ship as proprietary or out-of-tree `.ko` modules built against this exact KMI.

---

## 2. Mechanisms Governing Stock Module Loading

### A. `vermagic` & `CONFIG_MODVERSIONS` (`same_magic`)
Verified in `upstream/kernel-common/kernel/module/version.c` (`lines 79–88`):
- When `CONFIG_MODVERSIONS=y` and `.ko` contains `__versions` CRCs (`info->index.vers`), `same_magic()` skips the first space-delimited token (`UTS_RELEASE`) via `strcspn(amagic, " ")` and requires exact string equality only on `" SMP preempt mod_unload modversions aarch64"`.
- Setting `CONFIG_LOCALVERSION="-android15-8-g0393b5aebcd1-4k"` (matching `boot-debug.img` and all `344` vendor `.ko` modules) preserves even literal string identity alongside `CONFIG_MODVERSIONS`.

### B. Exported Symbol CRCs (`Module.symvers` / `__versions`)
- Stock `boot.img` (`gf9c84f40b6ba-ab14657223-4k`) exports `8,961` symbols (`CONFIG_TRIM_UNUSED_KSYMS=y`).
- Stock `boot-debug.img` (`g0393b5aebcd1-4k`) exports `16,163` symbols (`# CONFIG_TRIM_UNUSED_KSYMS is not set`).
- **Verified Equivalence:** Across all `8,828` shared symbols between `boot.img` and `boot-debug.img`, there are **`0` CRC mismatches**.
- **Vendor Closure (`scripts/verify-kernel-abi.py`):** Across all `344` vendor `.ko` modules (`171` in `vendor_ramdisk00` + `173` in `vendor_dlkm`), **`0` imports fail or mismatch** when resolved against `boot-debug/Module.symvers` + vendor/system module exports (`rfkill.ko` & `libarc4.ko` from `system_dlkm`).

### C. `CONFIG_CFI_CLANG=y` (Control Flow Integrity)
- Both stock kernels and all `.ko` modules are compiled with `CONFIG_CFI_CLANG=y` (`kCFI`, `# CONFIG_CFI_PERMISSIVE is not set`).
- Any custom kernel or module using indirect function-pointer callbacks (e.g., `drm_driver`, `file_operations`, `platform_driver`) must keep `CONFIG_CFI_CLANG=y` and matching function pointer prototypes so kCFI 32-bit type hashes match.

### D. `CONFIG_MODULE_SIG_PROTECT=y` & `CONFIG_MODULE_SIG=y`
- Stock configuration sets `CONFIG_MODULE_SIG=y`, `CONFIG_MODULE_SIG_PROTECT=y`, and `CONFIG_MODULE_SIG_FORCE=n`.
- Keeping `CONFIG_MODULE_SIG_PROTECT=y` enabled is **mandatory for ABI preservation** because disabling it removes `bool sig_ok` / GKI-protection fields inside `struct module`, altering CRCs of ~700 core exported symbols.
- Unsigned vendor `.ko` modules load cleanly provided they do not import GKI-protected internal symbols (`gki_is_module_protected_export`).

---

## 3. Known ABI-Breaking Options (Explicitly Avoided)

Verified via Kconfig inspection and `upstream/tb330fu-ubuntu` CRC measurements:
1. **`CONFIG_SYSVIPC=y`**: Adds SysV semaphore/shm pointers to `struct task_struct`, changing CRCs on scheduler/process symbols imported by nearly every vendor module. Use `CONFIG_POSIX_MQUEUE=y` + `CONFIG_IPC_NS=y` instead.
2. **`CONFIG_CGROUP_PIDS=y` / `CONFIG_CGROUP_DEVICE=y`**: Changes `CGROUP_SUBSYS_COUNT` (`css_set.subsys[]`), breaking thousands of symbol CRCs. Device sandboxing works via `CONFIG_CGROUP_BPF=y` (already `=y` in stock).
3. **`# CONFIG_MODULE_SIG_PROTECT is not set`**: Alters `struct module` layout and invalidates `device_driver`/`file_operations` symbol CRCs.

---

## 4. Compiled Kernel Offline CRC Verification Results (`VERIFIED`)

Verified against `build/tb330fu-kernel/vmlinux.symvers` (`16,382` exported symbols, `6.6.118-android15-8-g0393b5aebcd1-4k`) using `scripts/verify-kernel-abi.py`:

1. **Comparison vs. Stock `boot.img` (`8,961` exports):**
   - `common=8961`, `crc_mismatch=0`, `removed=0`, `added=7421`.
   - Every single GKI symbol exported by stock `boot.img` has an **identical** CRC in our compiled kernel.
2. **Comparison vs. Stock `boot-debug.img` (`16,163` exports):**
   - `common=16146`, `crc_mismatch=7`, `removed=17`, `added=236`.
   - The `7` CRC diffs (`gunyah_hypercall_vcpu_run`, `inet_proto_csum_replace_by_diff`, `register_quota_format`, `tcp_fastopen_defer_connect`, `trace_seq_bprintf`, `trace_vbprintk`, `trace_vprintk`) and `17` removed symbols (Android vendor hooks/tracepoints + `qdisc_warn_nonwc` + `virtio_transport_max_vsock_pkt_buf_size`) are **not** imported by any stock vendor `.ko` module.
3. **Vendor Module `__versions` Closure (`344` `.ko` modules):**
   - **`broken/mismatched imports: 0`** across all `171` `vendor_ramdisk00` and `173` `vendor_dlkm` modules (including `system_dlkm` `rfkill.ko`/`libarc4.ko` exports).
   - **Physical Status:** `NOT TESTED ON PHYSICAL DEVICE` (runtime `modprobe` / `kCFI` / hardware probe remain unverified until recovery is secured and device testing is approved).
