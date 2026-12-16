# TB330FU Bluetooth hardware enablement investigation

**Status:** Investigation only. No kernel, rootfs, firmware, device-tree, Wi-Fi, charging, or tablet changes were made. The only new files are under `copilot/`.

## 1. Confirmed hardware architecture

The TB330FU uses the MT6768/MT8786 MediaTek platform's SoC-integrated CONNSYS connectivity block. Bluetooth is not a USB or SDIO HCI device, and the stock tree does not describe it as a conventional AP-connected UART controller. The stock DT and the live Arch DT both expose `btif@1100c000` (`compatible = "mediatek,btif"`) with BTIF/APDMA registers, three interrupts, and clocks `btifc` and `apdmac` (`firmware-analysis/extracted/vendor_boot/dtb.dts:4259-4265`). No reset GPIO or regulator property is present on that BTIF node.

The stock vendor path is **BTIF → MediaTek STP/CONNSYS WMT → `bt_drv_connac1x` → `/dev/stpbt`**. Stock module metadata shows `bt_drv_connac1x` depends on `wmt_drv`, which depends on `btif_drv` and shared connectivity modules (`vendor_dlkm/lib/modules/modules.dep:31,130,193`). Binary metadata identifies `btif_drv` as “MTK BTIF Driver”; `bt_drv_connac1x` exports `BT_read`/`BT_write` file operations and contains `stpbt` strings. This character-device path does not itself register a Linux HCI controller.

On stock Android, Lenovo starts the vendor Bluetooth AIDL HAL (`IBluetoothHci/default`) and the vendor connectivity services. On Arch, BlueZ needs an additional HCI-facing userspace transport/bridge once the vendor character device is available. The project’s Ubuntu prototype uses `btattach` with H4 over a PTY to turn `/dev/stpbt` traffic into `hci0`; that is a Linux adaptation, not the stock Android driver path, and has not been validated on this Arch boot.

The upstream generic MediaTek `btmtkuart` driver does not bind this DT node: its OF match table lists MT7622, MT7663U, and MT7668U Bluetooth devices, not `mediatek,btif` (`upstream/kernel-common/drivers/bluetooth/btmtkuart.c:972-974`). `CONFIG_BT_MTKUART` and `CONFIG_BT_MTKSDIO` are unset in the project config.

## 2. Stock initialization and firmware comparison

Stock Lenovo init starts `/vendor/bin/wmt_loader` and `/vendor/bin/wmt_launcher -p /vendor/firmware/ -o 1` (`firmware-analysis/extracted/vendor/etc/init/init/hw/init_connectivity.rc:10-16`); a meta init RC also inserts `wmt_drv.ko` (`.../meta_init.connectivity.rc:12-17,31`). Stock `modules.load` includes `btif_drv.ko` near the start and `bt_drv_connac1x.ko` later (lines 2 and 118). The firmware inventory identifies `BT_FW.cfg` and `soc1_0_ram_bt_1a_1_hdr.bin` as the vendor CONNSYS/BT assets (`firmware-analysis/inventory/firmware-blobs.json:3-8,281-286`).

Read-only strings from `wmt_drv.ko` contain STP-BTIF and WMT/CONNSYS firmware diagnostics, consistent with the internal transport above. The stock binaries/source that define the exact command sequence are absent, so this report does not reconstruct or prescribe low-level WMT commands.

Both firmware files are present on the running Arch tablet and their SHA-256 values match the extracted Lenovo copies exactly. The live DT also contains the BTIF node. Therefore the evidence does **not** point to missing Bluetooth firmware or a missing BTIF DT node.

The stock WMT loader, WMT launcher, and Android HAL executable are not present in the extracted firmware tree; only their init RC/VINTF declarations are. The only Linux replacements found are Python tools under `upstream/tb330fu-ubuntu/`; their own descriptions say the WMT interactions were reverse-engineered from vendor binaries. Per the restriction against inventing undocumented WMT ioctls, those helpers are not recommended for execution or blind reuse.

## 3. Root cause: why there is no HCI controller

Read-only SSH inspection of the current tablet found:

- Running kernel: `6.6.118-android15-8-g0393b5aebcd1-4k`.
- Generic Bluetooth/HCI options are enabled as modules (`CONFIG_BT=m`, `CONFIG_BT_HCIUART=m`, H4 enabled), but the live `/lib/modules/<release>` has **no `.ko` files**. No Bluetooth, HCI-UART, BTIF, WMT, or Connac modules are loaded.
- The live `btif@1100c000` platform device exists but has no driver binding; `/dev/stpbt` and `/sys/class/bluetooth` are absent.
- No WMT/connectivity or HCI bridge service is installed. `bluetooth.service` reports `ConditionResult=no`; its unit requires `/sys/class/bluetooth`, so BlueZ is skipped because no HCI device was registered.

This is a **kernel-module packaging/build plus userspace initialization integration failure**, upstream of BlueZ. In particular:

1. `scripts/build-tb330fu-kernel.sh:73-81` prepares modules but only builds the kernel `Image`; it does not build/install `bluetooth.ko` or `hci_uart.ko`. The project config already enables these as modules.
2. `scripts/build-archarm-rootfs.sh:274-297` stages vendor modules and firmware. The current host-built rootfs contains the vendor BTIF/WMT/Connac modules, but lacks the generic Bluetooth core and HCI-UART modules. The only Bluetooth core/HCI-UART modules in extracted `system_dlkm` have a different vermagic (`gf9c...ab146...`) from the active/vendor kernel (`g039...`); do not mix them.
3. The live tablet rootfs is even less complete than the host-built rootfs: its module tree has only depmod metadata, no module payload. This suggests a deployed-rootfs/runtime mismatch; the exact deployment history is not established.
4. Arch has no WMT startup or HCI bridge service. `boot/stage1.sh:623-627` intentionally masks `/etc/modules-load.d`; its early list does not include Bluetooth. Do not unmask it globally, as that could auto-probe unrelated vendor modules.

The stock Android runtime capture corroborates the hardware path: it shows `bt_drv_connac1x`, `wmt_drv`, and `btif_drv` loaded and `IBluetoothHci/default` registered (`firmware-analysis/android-live/kernel/proc_modules_20261214T1211.txt:39-40,155`; `.../android-services/service_list_20261214T1211.txt:24`). The captured Bluetooth service also reports two crashes, so this is evidence of stock stack activation, not a claim that Android Bluetooth was perfectly stable.

One additional load gate remains unresolved: the active kernel has `CONFIG_MODULE_SIG_PROTECT=y` and `CONFIG_MODVERSIONS=y`; the stock vendor BT driver is unsigned in the inventory. No module load was attempted. Verify protected-symbol/signature compatibility before any future use—do not bypass it with `tb330fu_gkiunlock` or force-load modules.

## 4. Smallest practical fix (proposal only)

No DT or firmware change is indicated. The minimal complete route is:

1. Build `bluetooth.ko` and `hci_uart.ko` from the exact active `g039...` kernel tree/config and package those matching outputs. Do not copy the `gf9c...` system_dlkm variants.
2. Keep the matching vendor BTIF/WMT/Connac module closure in the rootfs and validate vermagic, dependencies, and protected-symbol policy before attempting runtime use.
3. Add a dedicated connectivity systemd unit and reviewed helper that starts after USB-NCM/SSH, performs only a vendor-verified WMT initialization, and then attaches a validated H4 bridge to `/dev/stpbt`. Start BlueZ only after an HCI device appears. Keep the global `modules-load.d` mask and leave the USB-NCM service untouched.

The WMT step is currently an approval blocker: the stock executable payloads were not found in the extraction, and the available Python replacements rely on reverse-engineered ioctl behavior. Do not synthesize a new sequence. The bridge’s BD-address and controller-command workarounds are also beyond the minimum needed to investigate HCI registration and should not be carried over without separate evidence.

## 5. Exact files implicated

**Would need changes after approval:**

- `scripts/build-tb330fu-kernel.sh` — build/install the matching generic Bluetooth core and HCI-UART modules.
- `scripts/build-archarm-rootfs.sh` — package and assert those outputs, preserve the existing vendor module set, and install/enable a dedicated connectivity unit.
- `systemd/tb330fu-connectivity.service` — new narrowly scoped startup unit ordered after USB-NCM/SSH.
- `rootfs/overlay/usr/libexec/tb330fu-connectivity` (or equivalent reviewed helper) — new WMT/HCI bridge startup; implementation is blocked until the WMT method is verified/approved.

**Existing candidate code to review, not blindly reuse:** `upstream/tb330fu-ubuntu/rootfs/overlay/usr/libexec/tb330fu-conn.sh`, `.../usr/local/sbin/tb330fu-wmt-loader`, `.../tb330fu-wmt-launcher`, `.../tb330fu-btd`, and `.../etc/systemd/system/tb330fu-btd.service`. The project backlog already tracks CONNSYS Wi-Fi/BT porting as unfinished (`docs/STAGE-22-NEXT-STEPS.md:12`).

No changes are currently indicated to `kernel/stock.config`, the DTB, firmware, Wi-Fi configuration, charging configuration, `boot/stage1.sh`, or USB-NCM/SSH units.

## 6. Safe validation procedure

**Host-side, before any device test:** build the matching kernel modules; verify `modinfo` vermagic equals the running kernel release; run staged `depmod` and check the complete vendor dependency closure; verify BT firmware hashes; audit module signatures/protected-symbol compatibility; validate the new service/helper syntax and ensure USB-NCM/SSH unit contents are unchanged. Do not use the mismatched system_dlkm modules.

**No physical validation was performed.** Under the current restrictions, do not load modules, start WMT, write hardware state, reboot, or flash. If a separate approval is later given for runtime validation, success criteria are: BTIF driver bound, `/dev/stpbt` present, `hci0` registered, `bluetooth.service` condition satisfied, and `bluetoothctl list` showing the controller—while confirming USB-NCM and SSH remain reachable. A scan/connection test would be a later functional test, not a prerequisite to diagnosing the current no-HCI failure.
