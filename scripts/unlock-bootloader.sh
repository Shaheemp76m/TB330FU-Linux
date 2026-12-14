#!/usr/bin/env bash
set -euo pipefail

# Stage 17: Preflight-gated bootloader unlock helper for Lenovo Tab M11 TB330FU (barley_row_wifi).
# Strictly validates host tools, single target identity, lock state, and unlock eligibility.
# NEVER bypasses Lenovo restrictions, NEVER uses SP Flash Tool, NEVER flashes or erases partitions.
# Pass --preflight-only (or --dry-run) to run all checks and print the exact command without unlocking.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG_DIR="$ROOT_DIR/build/logs"
ADB_BIN="${ADB_BIN:-adb}"
FASTBOOT_BIN="${FASTBOOT_BIN:-fastboot}"
PREFLIGHT_ONLY=0

case "${1:-}" in
  --preflight-only|--dry-run) PREFLIGHT_ONLY=1 ;;
  -h|--help)
    echo "Usage: $0 [--preflight-only|--dry-run]"
    exit 0
    ;;
  "") ;;
  *) echo "ERROR: unknown argument '$1'" >&2; exit 1 ;;
esac

for cmd in "$ADB_BIN" "$FASTBOOT_BIN" awk grep date; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing required tool: $cmd" >&2; exit 1; }
done

mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/unlock-preflight-$(date -u +%Y%m%dT%H%M%SZ).log"
log() { echo "$*" | tee -a "$LOG_FILE"; }
die() { echo "STOP: $*" | tee -a "$LOG_FILE" >&2; exit 1; }

log "=== TB330FU Bootloader Unlock Preflight (UTC $(date -u +%Y-%m-%dT%H:%M:%SZ)) ==="
log "adb_version: $("$ADB_BIN" version 2>/dev/null | head -n1 || echo unknown)"
log "fastboot_version: $("$FASTBOOT_BIN" --version 2>/dev/null | head -n1 || echo unknown)"

mapfile -t ADB_DEVS < <("$ADB_BIN" devices | awk 'NR>1 && $2=="device"{print $1}')
mapfile -t FB_DEVS < <("$FASTBOOT_BIN" devices | awk '$2=="fastboot"{print $1}')

TOTAL_DEVS=$(( ${#ADB_DEVS[@]} + ${#FB_DEVS[@]} ))
[ "$TOTAL_DEVS" -eq 1 ] || die "Expected exactly 1 connected device (ADB=${#ADB_DEVS[@]}, Fastboot=${#FB_DEVS[@]})."

MODE=""
SERIAL=""
if [ "${#ADB_DEVS[@]}" -eq 1 ]; then
  MODE="adb"
  SERIAL="${ADB_DEVS[0]}"
  log "connection_mode: adb (serial redacted)"
  BOARD="$("$ADB_BIN" -s "$SERIAL" shell getprop ro.product.board | tr -d '\r')"
  MODEL="$("$ADB_BIN" -s "$SERIAL" shell getprop ro.product.model | tr -d '\r')"
  LOCKED="$("$ADB_BIN" -s "$SERIAL" shell getprop ro.boot.flash.locked | tr -d '\r')"
  OEM_ALLOWED="$("$ADB_BIN" -s "$SERIAL" shell getprop sys.oem_unlock_allowed | tr -d '\r')"

  [ "$BOARD" = "barley_row_wifi" ] || die "Unexpected board '$BOARD' (expected barley_row_wifi)"
  [ "$MODEL" = "TB330FU" ] || die "Unexpected model '$MODEL' (expected TB330FU)"
  log "verified_identity: model=$MODEL board=$BOARD"
  log "lock_state: ro.boot.flash.locked=$LOCKED sys.oem_unlock_allowed=$OEM_ALLOWED"

  [ "$LOCKED" = "1" ] || die "Bootloader is not in locked state (ro.boot.flash.locked=$LOCKED)"
  [ "$OEM_ALLOWED" = "1" ] || die "OEM unlocking is disabled (sys.oem_unlock_allowed=$OEM_ALLOWED). Enable it in Developer Options first."

  UNLOCK_ABILITY="UNKNOWN (device currently in ADB mode; fastboot get_unlock_ability requires fastboot mode)"
  UNLOCKED_VAR="no (ADB ro.boot.flash.locked=1)"
else
  MODE="fastboot"
  SERIAL="${FB_DEVS[0]}"
  log "connection_mode: fastboot (serial redacted)"
  BL_VER="$("$FASTBOOT_BIN" -s "$SERIAL" getvar version-bootloader 2>&1 | awk -F': ' '/version-bootloader:/{print $2}' | tr -d '\r')"
  UNLOCKED_VAR="$("$FASTBOOT_BIN" -s "$SERIAL" getvar unlocked 2>&1 | awk -F': ' '/unlocked:/{print $2}' | tr -d '\r')"
  UNLOCK_ABILITY="$("$FASTBOOT_BIN" -s "$SERIAL" flashing get_unlock_ability 2>&1 | awk -F'= ' '/unlock_ability/{print $2}' | tr -d '\r')"

  case "$BL_VER" in
    barley_row_wifi-*) ;;
    *) die "Unexpected version-bootloader '$BL_VER' (expected prefix barley_row_wifi-)" ;;
  esac
  log "verified_identity: version-bootloader=$BL_VER"
  log "lock_state: unlocked=$UNLOCKED_VAR unlock_ability=$UNLOCK_ABILITY"

  [ "$UNLOCKED_VAR" = "no" ] || die "Bootloader already unlocked or unexpected state (unlocked=$UNLOCKED_VAR)"
  [ -n "$UNLOCK_ABILITY" ] && [ "$UNLOCK_ABILITY" != "0" ] || die "Bootloader reports unlock_ability=$UNLOCK_ABILITY (locked/ineligible)"
fi

log ""
log "=== Unlock Eligibility & Risk Analysis ==="
log "Observed fastboot get_unlock_ability note:"
log "  - When OEM unlocking is enabled, TB330FU lk has been observed to return 16777216 (0x01000000,"
log "    likely a byte-shifted/MSB 32-bit flag) rather than standard AOSP 1."
log "  - WARNING: 16777216 reflects the OEM-unlock toggle flag, NOT guaranteed Lenovo authorization."
log "  - Community reports on TB330FU Android 15 indicate 'fastboot flashing unlock' may be"
log "    rejected without a Lenovo-signed sn.img token."
log ""
log "Exact unlock command that would be executed (if in fastboot mode):"
log "  fastboot flashing unlock"
log ""
log "CONSEQUENCES:"
log "  - Unlocking a bootloader triggers a FACTORY RESET and ERASES ALL USER DATA (userdata)."
log "  - Stock recovery readiness is currently Level 1 (Windows Software Fix restoration untested)."
log ""
log "Preflight log saved (redacted): $LOG_FILE"

if [ "$PREFLIGHT_ONLY" -eq 1 ]; then
  log "PREFLIGHT_ONLY=1: Stopping cleanly without modifying the tablet."
  exit 0
fi

if [ "$MODE" != "fastboot" ]; then
  die "Device is in ADB mode; reboot manually to fastboot ('adb reboot bootloader') before confirming unlock."
fi

if [ ! -t 0 ]; then
  die "Non-interactive stdin detected; refusing to execute unlock without interactive confirmation."
fi

printf "Type 'UNLOCK TB330FU' to execute 'fastboot flashing unlock' (anything else aborts): "
read -r CONFIRM
if [ "$CONFIRM" != "UNLOCK TB330FU" ]; then
  die "Confirmation did not match. Aborted without modifying tablet."
fi

log "Executing user-confirmed command: fastboot flashing unlock"
"$FASTBOOT_BIN" -s "$SERIAL" flashing unlock 2>&1 | tee -a "$LOG_FILE"
