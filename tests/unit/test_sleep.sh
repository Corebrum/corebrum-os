#!/usr/bin/env bash
# Sleep stays off until Setup turns it on. The key and System row then lock and suspend.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
menu="${ROOT}/scripts/desktop/corebrum-sleep.sh"
power="${ROOT}/scripts/desktop/corebrum-power-menu.sh"
conf="${ROOT}/config/sway/config"
lid="${ROOT}/config/systemd/logind.conf.d/50-corebrum-sleep.conf"
fail=0

if ! grep -q '/usr/local/bin/corebrum-sleep refresh' "${ROOT}/scripts/desktop/corebrum-launcher.sh"; then
  echo "FAIL: Super+Space does not refresh Sleep" >&2
  fail=1
fi
if ! grep -q 'corebrum-sleep' "${ROOT}/config/menu/corebrum-menu.json"; then
  echo "FAIL: Setup does not list Sleep" >&2
  fail=1
fi
if ! grep -q 'corebrum-power-action-sleep' "${ROOT}/config/menu/corebrum-menu.json"; then
  echo "FAIL: System does not list the Sleep action" >&2
  fail=1
fi
if ! grep -q 'corebrum-sleep.sh' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: the desktop install does not copy Sleep" >&2
  fail=1
fi
if ! grep -q '/usr/local/bin/corebrum-sleep' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: desktop uninstall does not remove Sleep" >&2
  fail=1
fi
if ! grep -q '50-corebrum-sleep.conf' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: desktop uninstall does not remove the lid policy" >&2
  fail=1
fi
if ! grep -q 'HandleLidSwitch=suspend' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: a desktop install would overwrite an enabled lid policy" >&2
  fail=1
fi
if ! grep -q '/usr/local/bin/corebrum-sleep' "${ROOT}/scripts/validate/desktop.sh"; then
  echo "FAIL: desktop validation does not check Sleep" >&2
  fail=1
fi
if ! grep -q 'bindsym $mod+Shift+s exec /usr/local/bin/corebrum-sleep now' "$conf"; then
  echo "FAIL: Super+Shift+S does not sleep" >&2
  fail=1
fi
if ! grep -q 'exec /usr/local/bin/corebrum-sleep watch' "$conf"; then
  echo "FAIL: the session does not lock before sleep" >&2
  fail=1
fi
if grep -q 'busctl monitor' "$menu"; then
  echo "FAIL: Sleep listens with busctl monitor, which the session cannot use" >&2
  fail=1
fi
if grep -q 'busctl --system wait' "$menu"; then
  echo "FAIL: Sleep still waits with busctl wait, which systemd 255 does not have" >&2
  fail=1
fi
if ! grep -q 'gdbus monitor --system --dest org.freedesktop.login1' "$menu"; then
  echo "FAIL: Sleep does not wait for PrepareForSleep with gdbus monitor" >&2
  fail=1
fi
if ! grep -q 'sleep 5' "$menu"; then
  echo "FAIL: a failed Sleep listener can spin without a backoff" >&2
  fail=1
fi
if ! grep -qx 'libglib2.0-bin' "${ROOT}/manifests/packages/desktop.txt"; then
  echo "FAIL: the desktop profile does not install gdbus" >&2
  fail=1
fi
if ! grep -q '/usr/local/bin/corebrum-sleep lock-for-sleep' "${ROOT}/scripts/desktop/corebrum-swayidle.sh"; then
  echo "FAIL: swayidle does not lock before sleep" >&2
  fail=1
fi
if ! grep -q 'corebrum-apple-bce-sleep.sh' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: the desktop install does not restore the T2 keyboard after sleep" >&2
  fail=1
fi
if ! grep -q '/usr/lib/systemd/system-sleep/corebrum-apple-bce' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: desktop uninstall leaves the T2 sleep hook" >&2
  fail=1
fi
if grep -q 'systemctl hibernate' "$menu"; then
  echo "FAIL: Sleep offers hibernate" >&2
  fail=1
fi

runtime="$(mktemp -d)"
state="$(mktemp -d)"
export XDG_RUNTIME_DIR="$runtime"
export XDG_STATE_HOME="$state"
export COREBRUM_SLEEP_STUB=1

output="$(bash "$menu" lines)"
if [[ "$output" != $'Off   on\nOn' ]]; then
  echo "FAIL: default Sleep list was ${output}" >&2
  fail=1
fi
if [[ "$(bash "$menu" enabled)" != "no" ]]; then
  echo "FAIL: Sleep defaults to on" >&2
  fail=1
fi
if [[ "$(bash "$menu" can-suspend)" != "no" ]]; then
  echo "FAIL: stub Sleep claims the machine can suspend" >&2
  fail=1
fi

output="$(bash "$menu" now)"
if [[ "$output" != "sleep-off" ]]; then
  echo "FAIL: the shortcut slept while Sleep was off (${output})" >&2
  fail=1
fi

output="$(COREBRUM_SLEEP_CHOICE='On' bash "$menu" open)"
if [[ "$(tail -n 1 <<<"$output")" != "sleep on" ]]; then
  echo "FAIL: turning Sleep on was ${output}" >&2
  fail=1
fi
if [[ "$output" != *'HandleLidSwitch=suspend'* ]]; then
  echo "FAIL: Sleep on does not suspend on lid close" >&2
  fail=1
fi
if [[ "$output" != *'HandleLidSwitchDocked=ignore'* ]]; then
  echo "FAIL: a docked lid would suspend" >&2
  fail=1
fi
if [[ "$(tr -d '[:space:]' <"${state}/corebrum/sleep-mode")" != "on" ]]; then
  echo "FAIL: Sleep on was not saved" >&2
  fail=1
fi

generated="$(mktemp)"
bash "$menu" lid-text off >"$generated"
if ! cmp -s "$generated" "$lid"; then
  echo "FAIL: the installed lid policy does not match Sleep off" >&2
  fail=1
fi
rm -f "$generated"

output="$(COREBRUM_SLEEP_CAN_SUSPEND=yes bash "$menu" now)"
if [[ "$output" != $'lock\nsystemctl suspend' ]]; then
  echo "FAIL: sleep now was ${output}" >&2
  fail=1
fi

output="$(bash "$menu" now)"
if [[ "$output" != "sleep-unavailable" ]]; then
  echo "FAIL: sleep ran when suspend is unavailable (${output})" >&2
  fail=1
fi

output="$(COREBRUM_SLEEP_CHOICE='Off' bash "$menu" open)"
if [[ "$output" != *'HandleLidSwitch=ignore'* || "$(tail -n 1 <<<"$output")" != "sleep off" ]]; then
  echo "FAIL: turning Sleep off was ${output}" >&2
  fail=1
fi

printf 'maybe\n' >"${state}/corebrum/sleep-mode"
if [[ "$(bash "$menu" enabled)" != "no" ]]; then
  echo "FAIL: an unknown Sleep value was treated as on" >&2
  fail=1
fi

if COREBRUM_SLEEP_CHOICE='Hibernate' bash "$menu" open >/dev/null 2>&1; then
  echo "FAIL: an unknown Sleep row was accepted" >&2
  fail=1
fi

printf 'on\n' >"${state}/corebrum/sleep-mode"
output="$(COREBRUM_SLEEP_CAN_SUSPEND=yes bash "$power" lines)"
if [[ "$output" != $'Sleep\nLog out\nReboot\nPower off' ]]; then
  echo "FAIL: System list with Sleep on was ${output}" >&2
  fail=1
fi
output="$(COREBRUM_POWER_STUB=1 COREBRUM_POWER_CHOICE='Sleep' bash "$power" open)"
if [[ "$output" != $'Sleep\nCancel' ]]; then
  echo "FAIL: Sleep confirm was ${output}" >&2
  fail=1
fi
output="$(COREBRUM_POWER_STUB=1 COREBRUM_POWER_CONFIRM='Sleep' bash "$power" launch sleep)"
if [[ "$output" != "/usr/local/bin/corebrum-sleep now" ]]; then
  echo "FAIL: Sleep command was ${output}" >&2
  fail=1
fi

XDG_RUNTIME_DIR="$runtime" COREBRUM_SLEEP_CAN_SUSPEND=yes bash "$power" refresh
leaf="${runtime}/corebrum/applications/corebrum-power-action-sleep.desktop"
if ! grep -q '^Name=Sleep$' "$leaf"; then
  echo "FAIL: System did not write the Sleep row" >&2
  fail=1
fi
if ! grep -q '^NoDisplay=true$' "$leaf"; then
  echo "FAIL: Sleep is visible in the flat idle list" >&2
  fail=1
fi

output="$(bash "$menu" lock-for-sleep)"
if [[ "$output" != "lock" ]]; then
  echo "FAIL: lock-for-sleep was ${output}" >&2
  fail=1
fi

hook="${ROOT}/scripts/desktop/corebrum-apple-bce-sleep.sh"
if grep -q '/unbind' "$hook"; then
  echo "FAIL: the T2 sleep hook unbinds the bridge" >&2
  fail=1
fi
fake="$(mktemp -d)"
mkdir -p "${fake}/bridge" "${fake}/sys/apple-bce/bce-vhci/5-5/power" "${fake}/usb/2-1/power" "${fake}/usb/5-5:1.0/power"
printf '1\n' >"${fake}/pm_async"
printf '1\n' >"${fake}/sys/apple-bce/bce-vhci/5-5/power/persist"
printf 'Apple Internal Keyboard / Trackpad\n' >"${fake}/sys/apple-bce/bce-vhci/5-5/product"
printf '1\n' >"${fake}/usb/2-1/power/persist"
printf '1\n' >"${fake}/usb/5-5:1.0/power/persist"
ln -s "../sys/apple-bce/bce-vhci/5-5" "${fake}/usb/5-5"
COREBRUM_APPLE_BCE_NO_SYNC=1 \
  COREBRUM_APPLE_BCE_DRIVER="${fake}/bridge" \
  COREBRUM_PM_ASYNC="${fake}/pm_async" \
  COREBRUM_USB_DEVICES="${fake}/usb" \
  COREBRUM_APPLE_BCE_LOG="${fake}/log" \
  sh "$hook" pre
if [[ "$(tr -d '[:space:]' <"${fake}/pm_async")" != "0" ]]; then
  echo "FAIL: T2 sleep hook left parallel resume enabled" >&2
  fail=1
fi
if [[ "$(tr -d '[:space:]' <"${fake}/sys/apple-bce/bce-vhci/5-5/power/persist")" != "0" ]]; then
  echo "FAIL: T2 sleep hook kept the keyboard across suspend" >&2
  fail=1
fi
if [[ "$(tr -d '[:space:]' <"${fake}/usb/2-1/power/persist")" != "1" ]]; then
  echo "FAIL: T2 sleep hook changed a USB device that is not on the bridge" >&2
  fail=1
fi
if ! grep -q 'pm_async=0' "${fake}/log"; then
  echo "FAIL: T2 sleep hook did not record the resume order" >&2
  fail=1
fi
COREBRUM_APPLE_BCE_NO_SYNC=1 \
  COREBRUM_APPLE_BCE_DRIVER="${fake}/bridge" \
  COREBRUM_USB_DEVICES="${fake}/usb" \
  COREBRUM_APPLE_BCE_LOG="${fake}/log" \
  sh "$hook" post
if ! grep -q 'post keyboard present' "${fake}/log"; then
  echo "FAIL: T2 sleep hook did not see the keyboard after resume" >&2
  fail=1
fi
printf '1\n' >"${fake}/pm_async"
if ! COREBRUM_APPLE_BCE_NO_SYNC=1 \
  COREBRUM_APPLE_BCE_DRIVER="${fake}/missing" \
  COREBRUM_PM_ASYNC="${fake}/pm_async" \
  COREBRUM_APPLE_BCE_LOG="${fake}/missing.log" \
  sh "$hook" pre; then
  echo "FAIL: T2 sleep hook fails when the driver is absent" >&2
  fail=1
fi
if [[ "$(tr -d '[:space:]' <"${fake}/pm_async")" != "1" ]]; then
  echo "FAIL: a machine without the T2 bridge changed resume order" >&2
  fail=1
fi
rm -rf "$fake"

rm -rf "$runtime" "$state"
if [[ "$fail" -ne 0 ]]; then
  exit 1
fi
echo "sleep unit tests passed"
