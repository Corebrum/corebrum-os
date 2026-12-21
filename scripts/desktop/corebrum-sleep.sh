#!/usr/bin/env bash
# Opt-in suspend to RAM. Off until Setup → Sleep is On.
# Super+Shift+S and System → Sleep lock, then suspend.
# Lid close follows the same switch.
set -euo pipefail

COREBRUM_SLEEP_ON_MARK='   on'
COREBRUM_SLEEP_LID_DEST="/etc/systemd/logind.conf.d/50-corebrum-sleep.conf"

corebrum_sleep_die() {
  printf 'corebrum-sleep: %s\n' "$1" >&2
  exit 1
}

corebrum_sleep_state_dir() {
  local root="${XDG_STATE_HOME:-${HOME}/.local/state}"
  printf '%s\n' "${root}/corebrum"
}

corebrum_sleep_runtime_dir() {
  local root="${XDG_RUNTIME_DIR:-/tmp/corebrum-sleep-${UID}}"
  printf '%s\n' "${root}/corebrum"
}

corebrum_sleep_self() {
  if [[ "$0" == "bash" || "$0" == */bash ]]; then
    readlink -f "${BASH_SOURCE[0]}"
  else
    readlink -f "$0"
  fi
}

corebrum_sleep_mode() {
  local mode file
  if [[ -n "${COREBRUM_SLEEP_MODE:-}" ]]; then
    mode="$COREBRUM_SLEEP_MODE"
  else
    file="$(corebrum_sleep_state_dir)/sleep-mode"
    if [[ -f "$file" ]]; then
      mode="$(tr -d '[:space:]' <"$file")"
    else
      mode=off
    fi
  fi
  case "$mode" in
    on | off) printf '%s\n' "$mode" ;;
    *) printf 'off\n' ;;
  esac
}

corebrum_sleep_enabled() {
  [[ "$(corebrum_sleep_mode)" == on ]]
}

corebrum_sleep_can_suspend() {
  local value
  if [[ -n "${COREBRUM_SLEEP_CAN_SUSPEND:-}" ]]; then
    [[ "${COREBRUM_SLEEP_CAN_SUSPEND}" == yes ]]
    return
  fi
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    return 1
  fi
  if ! command -v busctl >/dev/null 2>&1; then
    return 1
  fi
  value="$(busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanSuspend 2>/dev/null || true)"
  [[ "$value" == *'"yes"'* || "$value" == *'"challenge"'* ]]
}

corebrum_sleep_lid_text() {
  local mode="$1" action=ignore
  if [[ "$mode" == on ]]; then
    action=suspend
  fi
  cat <<EOF
# Managed by Corebrum. Setup → Sleep rewrites this file.
[Login]
HandleLidSwitch=${action}
HandleLidSwitchExternalPower=${action}
HandleLidSwitchDocked=ignore
EOF
}

corebrum_sleep_notify() {
  local summary="$1" body="$2"
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    return 0
  fi
  if ! command -v notify-send >/dev/null 2>&1; then
    printf 'corebrum-sleep: %s\n' "$body" >&2
    return 0
  fi
  notify-send \
    --app-name=Corebrum \
    --urgency=low \
    --expire-time=4000 \
    --hint=string:x-canonical-private-synchronous:sleep \
    "$summary" \
    "$body" || true
}

corebrum_sleep_apply_lid() {
  local mode="$1" self tmp
  case "$mode" in
    on | off) ;;
    *) corebrum_sleep_die "lid action must be on or off" ;;
  esac
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'lid %s\n' "$mode"
    corebrum_sleep_lid_text "$mode"
    return 0
  fi
  if [[ "$(id -u)" -ne 0 ]]; then
    self="$(corebrum_sleep_self)"
    if ! command -v pkexec >/dev/null 2>&1; then
      corebrum_sleep_notify "Sleep" "pkexec is required to set the lid action."
      corebrum_sleep_die "pkexec is required to set the lid action"
    fi
    if ! pkexec "$self" apply-lid "$mode"; then
      corebrum_sleep_notify "Sleep" "Could not set the lid action."
      corebrum_sleep_die "could not set the lid action"
    fi
    return 0
  fi
  mkdir -p "$(dirname "$COREBRUM_SLEEP_LID_DEST")"
  tmp="$(mktemp)"
  corebrum_sleep_lid_text "$mode" >"$tmp"
  if [[ -f "$COREBRUM_SLEEP_LID_DEST" ]] && cmp -s "$tmp" "$COREBRUM_SLEEP_LID_DEST"; then
    rm -f "$tmp"
    return 0
  fi
  install -m 644 "$tmp" "$COREBRUM_SLEEP_LID_DEST"
  rm -f "$tmp"
  if [[ "${COREBRUM_SLEEP_SKIP_LOGIND_RESTART:-0}" == 1 ]]; then
    return 0
  fi
  # The parent, still in the user session, is the one that can show a notification.
  if ! systemctl restart systemd-logind; then
    printf 'corebrum-sleep: lid close follows this choice after the next boot\n' >&2
  fi
}

corebrum_sleep_set() {
  local mode="$1" dir
  case "$mode" in
    on | off) ;;
    *) corebrum_sleep_die "Sleep must be on or off" ;;
  esac
  corebrum_sleep_apply_lid "$mode"
  dir="$(corebrum_sleep_state_dir)"
  mkdir -p "$dir"
  printf '%s\n' "$mode" >"${dir}/sleep-mode"
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'sleep %s\n' "$mode"
    return 0
  fi
  if [[ "$mode" == on ]]; then
    corebrum_sleep_notify "Sleep" "Sleep is on. Super+Shift+S locks and suspends. Closing the lid does too."
  else
    corebrum_sleep_notify "Sleep" "Sleep is off. Closing the lid stays awake."
  fi
}

corebrum_sleep_lines() {
  local mode
  mode="$(corebrum_sleep_mode)"
  if [[ "$mode" == on ]]; then
    printf 'Off\nOn%s\n' "$COREBRUM_SLEEP_ON_MARK"
  else
    printf 'Off%s\nOn\n' "$COREBRUM_SLEEP_ON_MARK"
  fi
}

corebrum_sleep_entry_name() {
  printf 'Sleep\n'
}

corebrum_sleep_refresh() {
  local dir
  dir="$(corebrum_sleep_runtime_dir)/applications"
  mkdir -p "$dir"
  cat >"${dir}/corebrum-sleep.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Sleep
GenericName=Sleep
Comment=Turn suspend to RAM on or off
Keywords=sleep;suspend;lid;
Exec=/usr/local/bin/corebrum-sleep open
Icon=system-suspend
Terminal=false
Categories=Settings;
StartupNotify=false
EOF
}

corebrum_sleep_apply_choice() {
  local choice="$1"
  choice="${choice%"${COREBRUM_SLEEP_ON_MARK}"}"
  case "$choice" in
    Off) corebrum_sleep_set off ;;
    On) corebrum_sleep_set on ;;
    *) corebrum_sleep_die "unknown Sleep choice" ;;
  esac
}

corebrum_sleep_pick() {
  local choice="$1"
  [[ -n "$choice" ]] || return 0
  corebrum_sleep_apply_choice "$choice"
}

corebrum_sleep_open() {
  local choice
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 && -z "${COREBRUM_SLEEP_CHOICE:-}" ]]; then
    corebrum_sleep_lines
    return 0
  fi
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    choice="$COREBRUM_SLEEP_CHOICE"
    [[ -n "$choice" ]] || return 0
    corebrum_sleep_apply_choice "$choice"
    return 0
  fi
  choice="$(corebrum_sleep_lines | fuzzel \
    --config /etc/corebrum/fuzzel/fuzzel.ini \
    --dmenu \
    --prompt 'Sleep  ' \
    --width 24 \
    --lines 2)" || return 0
  [[ -n "$choice" ]] || return 0
  corebrum_sleep_apply_choice "$choice"
}

corebrum_sleep_lock_cmd() {
  local lock_cmd
  lock_cmd="$(command -v corebrum-lock 2>/dev/null || true)"
  if [[ -z "$lock_cmd" && -x /usr/local/bin/corebrum-lock ]]; then
    lock_cmd=/usr/local/bin/corebrum-lock
  fi
  [[ -n "$lock_cmd" ]] || return 1
  printf '%s\n' "$lock_cmd"
}

corebrum_sleep_gtklock_up() {
  pgrep -x gtklock >/dev/null 2>&1
}

corebrum_sleep_lock_background() {
  local lock_cmd pid i
  if corebrum_sleep_gtklock_up; then
    return 0
  fi
  lock_cmd="$(corebrum_sleep_lock_cmd)" || return 1
  nohup "$lock_cmd" >/dev/null 2>&1 &
  pid=$!
  # gtklock has the screen once it stays up. The compositor grants the
  # session lock before the process settles, and the caller then releases
  # the sleep delay.
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if ! kill -0 "$pid" 2>/dev/null; then
      return 1
    fi
    sleep 0.1
  done
  corebrum_sleep_gtklock_up
}

# Start gtklock and return once it is holding the screen. A second caller
# waits for the first instead of starting another lock.
corebrum_sleep_lock_for_sleep() {
  local flag i
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'lock\n'
    return 0
  fi
  if corebrum_sleep_gtklock_up; then
    return 0
  fi
  flag="$(corebrum_sleep_runtime_dir)/locking"
  mkdir -p "$(dirname "$flag")"
  if ! mkdir "$flag" 2>/dev/null; then
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      if corebrum_sleep_gtklock_up; then
        return 0
      fi
      sleep 0.1
    done
    return 1
  fi
  if corebrum_sleep_lock_background; then
    rmdir "$flag" 2>/dev/null || true
    return 0
  fi
  rmdir "$flag" 2>/dev/null || true
  return 1
}

# Wait for logind PrepareForSleep. $1 is true (suspend) or false (resume).
# Optional $2 is a timeout in seconds. gdbus monitor uses a match rule, so
# the session does not need BecomeMonitor. Ubuntu 24.04 busctl has no wait verb.
corebrum_sleep_wait_prepare_signal() {
  local want="$1"
  local timeout_sec="${2:-}"
  local line monitor_pid fifo status=1
  local deadline=0 remain

  if ! command -v gdbus >/dev/null 2>&1; then
    return 1
  fi

  mkdir -p "$(corebrum_sleep_runtime_dir)"
  fifo="$(corebrum_sleep_runtime_dir)/prepare-for-sleep.$$"
  rm -f "$fifo"
  mkfifo "$fifo"
  gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1 >"$fifo" &
  monitor_pid=$!
  # Keep the fifo open so each read does not wait for a new writer.
  exec 3<"$fifo"
  if [[ -n "$timeout_sec" ]]; then
    deadline=$((SECONDS + timeout_sec))
  fi

  while true; do
    if [[ -n "$timeout_sec" ]]; then
      remain=$((deadline - SECONDS))
      if (( remain <= 0 )); then
        break
      fi
      if ! IFS= read -r -t "$remain" line <&3; then
        break
      fi
    elif ! IFS= read -r line <&3; then
      break
    fi
    if [[ "$line" == *PrepareForSleep* ]]; then
      if [[ "$want" == true && "$line" == *true* ]]; then
        status=0
        break
      fi
      if [[ "$want" == false && "$line" == *false* ]]; then
        status=0
        break
      fi
    fi
  done

  kill "$monitor_pid" >/dev/null 2>&1 || true
  wait "$monitor_pid" >/dev/null 2>&1 || true
  exec 3<&-
  rm -f "$fifo"
  return "$status"
}

# Hold a delay inhibitor until logind asks to sleep, then lock and release it.
# BecomeMonitor is denied for this session, so the watcher uses gdbus monitor.
corebrum_sleep_prepare() {
  local i
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'prepare\n'
    return 0
  fi
  if ! command -v gdbus >/dev/null 2>&1; then
    return 1
  fi
  while true; do
    if ! corebrum_sleep_wait_prepare_signal true; then
      return 1
    fi
    # Keep the inhibitor until the screen is locked. Releasing it earlier
    # lets the lid suspend an unlocked session.
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do
      if corebrum_sleep_lock_for_sleep; then
        return 0
      fi
      sleep 0.5
    done
    printf 'corebrum-sleep: could not lock before sleep\n' >&2
    return 1
  done
}

corebrum_sleep_watch() {
  local self
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'watch\n'
    return 0
  fi
  if ! command -v systemd-inhibit >/dev/null 2>&1 || ! command -v gdbus >/dev/null 2>&1; then
    return 0
  fi
  self="$(corebrum_sleep_self)"
  while true; do
    if ! systemd-inhibit \
      --what=sleep \
      --mode=delay \
      --who=Corebrum \
      --why='Lock the screen before sleep' \
      "$self" prepare; then
      # A missing listener or a denied inhibit must not spin.
      sleep 5
      continue
    fi
    # The inhibitor is released so this sleep can proceed. Stay out of the
    # way until resume, or for a few seconds, before taking another one.
    # A new inhibitor in that gap would delay the sleep that just unlocked.
    corebrum_sleep_wait_prepare_signal false 15 || sleep 1
  done
}

corebrum_sleep_now() {
  if ! corebrum_sleep_enabled; then
    if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
      printf 'sleep-off\n'
      return 0
    fi
    corebrum_sleep_notify "Sleep" "Sleep is off. Turn it on under Setup → Sleep."
    return 0
  fi
  if ! corebrum_sleep_can_suspend; then
    if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
      printf 'sleep-unavailable\n'
      return 0
    fi
    corebrum_sleep_notify "Sleep" "Sleep is not available on this machine."
    return 0
  fi
  if [[ "${COREBRUM_SLEEP_STUB:-0}" == 1 ]]; then
    printf 'lock\nsystemctl suspend\n'
    return 0
  fi
  if ! corebrum_sleep_lock_for_sleep; then
    corebrum_sleep_notify "Sleep" "Could not lock the screen, so sleep was not started."
    return 1
  fi
  systemctl suspend || corebrum_sleep_notify "Sleep" "Could not sleep."
}

usage() {
  cat <<'EOF'
Usage: corebrum-sleep refresh|open|pick CHOICE|set on|off|lines|enabled|can-suspend|now|lock-for-sleep|watch|prepare|apply-lid on|off|lid-text on|off|entry-name|data-dir
EOF
}

cmd="${1:-}"
case "$cmd" in
  refresh) corebrum_sleep_refresh ;;
  open) corebrum_sleep_open ;;
  pick) corebrum_sleep_pick "${2:-}" ;;
  set) corebrum_sleep_set "${2:-}" ;;
  lines) corebrum_sleep_lines ;;
  enabled)
    if corebrum_sleep_enabled; then
      printf 'yes\n'
    else
      printf 'no\n'
    fi
    ;;
  can-suspend)
    if corebrum_sleep_can_suspend; then
      printf 'yes\n'
    else
      printf 'no\n'
    fi
    ;;
  now) corebrum_sleep_now ;;
  lock-for-sleep) corebrum_sleep_lock_for_sleep ;;
  watch) corebrum_sleep_watch ;;
  prepare) corebrum_sleep_prepare ;;
  apply-lid) corebrum_sleep_apply_lid "${2:-}" ;;
  lid-text) corebrum_sleep_lid_text "${2:-}" ;;
  entry-name) corebrum_sleep_entry_name ;;
  data-dir) corebrum_sleep_runtime_dir ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
    exit 1
    ;;
esac
