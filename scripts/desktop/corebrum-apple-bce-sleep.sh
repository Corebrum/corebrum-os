#!/bin/sh
# The internal keyboard and trackpad on a T2 Mac hang off the apple-bce bridge.
# With parallel resume, those USB devices reset before the bridge is restored.
# The kernel then reports that the firmware changed and the keyboard is gone.
# Suspend devices one at a time, and do not keep the old USB device across
# sleep. Leave the bridge bound. Unbinding it does not bring the keyboard back.
# Machines without this driver exit without doing anything.
set -u

bridge_drv="${COREBRUM_APPLE_BCE_DRIVER:-/sys/bus/pci/drivers/apple-bce}"
pm_async="${COREBRUM_PM_ASYNC:-/sys/power/pm_async}"
usb_root="${COREBRUM_USB_DEVICES:-/sys/bus/usb/devices}"
log="${COREBRUM_APPLE_BCE_LOG:-/var/log/corebrum/apple-bce-sleep.log}"

log_line() {
  mkdir -p "$(dirname "$log")" 2>/dev/null || return 0
  printf '%s %s\n' "$(date -Iseconds 2>/dev/null || date)" "$*" >>"$log" 2>/dev/null || true
}

quiesce_keyboard() {
  dev="$1"
  persist="${dev}/power/persist"
  [ -e "$persist" ] || return 0
  if ! printf '0\n' >"$persist"; then
    log_line "could not clear persist for ${dev}"
  fi
}

case "${1:-}" in
  pre)
    [ -d "$bridge_drv" ] || exit 0
    log_line "pre suspend"
    if [ -e "$pm_async" ]; then
      if printf '0\n' >"$pm_async"; then
        log_line "pm_async=0"
      else
        log_line "could not set pm_async"
      fi
    fi
    for dev in "$usb_root"/*; do
      [ -e "$dev" ] || continue
      name="$(basename "$dev")"
      case "$name" in
        *:* | usb*) continue ;;
      esac
      target="$(readlink -f "$dev" 2>/dev/null || true)"
      case "$target" in
        *apple-bce* | *bce-vhci*) quiesce_keyboard "$dev" ;;
      esac
    done
    log_line "pre done"
    ;;
  post)
    [ -d "$bridge_drv" ] || exit 0
    if [ -e "$usb_root" ]; then
      found=0
      for dev in "$usb_root"/*; do
        [ -f "$dev/product" ] || continue
        if grep -q 'Apple Internal Keyboard' "$dev/product" 2>/dev/null; then
          found=1
        fi
      done
      if [ "$found" -eq 1 ]; then
        log_line "post keyboard present"
      else
        log_line "post keyboard missing"
      fi
    fi
    ;;
esac

if [ "${COREBRUM_APPLE_BCE_NO_SYNC:-0}" != 1 ]; then
  sync
fi
exit 0
