#!/usr/bin/env bash
set -euo pipefail

# Host-only validation of scripts/unlock-bootloader.sh using mock adb/fastboot binaries.
# Never touches the physical tablet.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT_DIR/scripts/unlock-bootloader.sh"
MOCK_DIR="$ROOT_DIR/build/tests/mock-unlock"

rm -rf "$MOCK_DIR"
mkdir -p "$MOCK_DIR"

make_mocks() {
  local adb_devs="$1" fb_devs="$2" board="$3" model="$4" locked="$5" oem="$6" fb_bl="$7" fb_unl="$8" fb_ab="$9"
  cat > "$MOCK_DIR/adb" <<EOF
#!/usr/bin/env bash
if [ "\$1" = "version" ]; then echo "Android Debug Bridge version 1.0.41"; exit 0; fi
if [ "\$1" = "devices" ]; then printf "List of devices attached\n%s\n" "$adb_devs"; exit 0; fi
if [ "\$1" = "-s" ] && [ "\$3" = "shell" ] && [ "\$4" = "getprop" ]; then
  case "\$5" in
    ro.product.board) echo "$board" ;;
    ro.product.model) echo "$model" ;;
    ro.boot.flash.locked) echo "$locked" ;;
    sys.oem_unlock_allowed) echo "$oem" ;;
  esac
  exit 0
fi
exit 1
EOF
  cat > "$MOCK_DIR/fastboot" <<EOF
#!/usr/bin/env bash
if [ "\$1" = "--version" ]; then echo "fastboot version 37.0.0p1"; exit 0; fi
if [ "\$1" = "devices" ]; then printf "%s\n" "$fb_devs"; exit 0; fi
if [ "\$1" = "-s" ] && [ "\$3" = "getvar" ]; then
  case "\$4" in
    version-bootloader) echo "version-bootloader: $fb_bl" ;;
    unlocked) echo "unlocked: $fb_unl" ;;
  esac
  exit 0
fi
if [ "\$1" = "-s" ] && [ "\$3" = "flashing" ] && [ "\$4" = "get_unlock_ability" ]; then
  echo "(bootloader) unlock_ability = $fb_ab"
  exit 0
fi
echo "MOCK_UNLOCK_CALLED"
exit 99
EOF
  chmod +x "$MOCK_DIR/adb" "$MOCK_DIR/fastboot"
}

export ADB_BIN="$MOCK_DIR/adb"
export FASTBOOT_BIN="$MOCK_DIR/fastboot"

echo "=== Test 1: Valid ADB preflight-only passes ==="
make_mocks "MOCK123	device" "" "barley_row_wifi" "TB330FU" "1" "1" "" "" ""
"$SCRIPT" --preflight-only >/dev/null
echo "  [PASS] Valid ADB preflight passed"

echo "=== Test 2: Valid Fastboot preflight-only passes ==="
make_mocks "" "MOCK123	fastboot" "" "" "" "" "barley_row_wifi-d87cdc5" "no" "16777216"
"$SCRIPT" --preflight-only >/dev/null
echo "  [PASS] Valid Fastboot preflight passed"

echo "=== Test 3: Reject wrong board ==="
make_mocks "MOCK123	device" "" "wrong_board" "TB330FU" "1" "1" "" "" ""
if "$SCRIPT" --preflight-only 2>/dev/null; then exit 1; fi
echo "  [PASS] Rejected wrong board"

echo "=== Test 4: Reject multiple devices ==="
make_mocks $'DEV1\tdevice\nDEV2\tdevice' "" "barley_row_wifi" "TB330FU" "1" "1" "" "" ""
if "$SCRIPT" --preflight-only 2>/dev/null; then exit 1; fi
echo "  [PASS] Rejected multiple devices"

echo "=== Test 5: Reject unlock_ability=0 ==="
make_mocks "" "MOCK123	fastboot" "" "" "" "" "barley_row_wifi-d87cdc5" "no" "0"
if "$SCRIPT" --preflight-only 2>/dev/null; then exit 1; fi
echo "  [PASS] Rejected unlock_ability=0"

echo "=== Test 6: Reject non-matching interactive confirmation without unlocking ==="
make_mocks "" "MOCK123	fastboot" "" "" "" "" "barley_row_wifi-d87cdc5" "no" "16777216"
if printf "no\n" | "$SCRIPT" 2>/dev/null; then exit 1; fi
echo "  [PASS] Rejected non-matching confirmation"

echo "TEST_UNLOCK_SCRIPT: VERIFIED"
