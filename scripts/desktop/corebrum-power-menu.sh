#!/usr/bin/env bash
# Super+Space power menu. Sleep, log out, reboot, and power off each ask again.
# Sleep is listed only after Setup → Sleep is On and logind can suspend.
set -euo pipefail

corebrum_power_die() {
  printf 'corebrum-power-menu: %s\n' "$1" >&2
  exit 1
}

corebrum_power_data_dir() {
  local root="${XDG_RUNTIME_DIR:-/tmp/corebrum-launcher-${UID}}"
  printf '%s\n' "${root}/corebrum"
}

corebrum_power_sleep_cmd() {
  local here
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "${here}/corebrum-sleep.sh" ]]; then
    printf '%s\n' "${here}/corebrum-sleep.sh"
    return 0
  fi
  if [[ -x "${here}/corebrum-sleep" ]]; then
    printf '%s\n' "${here}/corebrum-sleep"
    return 0
  fi
  return 1
}

corebrum_power_sleep_offered() {
  local cmd enabled can
  cmd="$(corebrum_power_sleep_cmd)" || return 1
  enabled="$("$cmd" enabled 2>/dev/null || true)"
  [[ "$enabled" == yes ]] || return 1
  can="$("$cmd" can-suspend 2>/dev/null || true)"
  [[ "$can" == yes ]]
}

corebrum_power_lines() {
  if corebrum_power_sleep_offered; then
    printf '%s\n' "Sleep"
  fi
  printf '%s\n' "Log out" "Reboot" "Power off"
}

corebrum_power_confirm_lines() {
  printf '%s\n' "$1" "Cancel"
}

corebrum_power_command() {
  case "$1" in
    "Sleep") printf '%s\n' "/usr/local/bin/corebrum-sleep now" ;;
    "Log out") printf '%s\n' "swaymsg exit" ;;
    "Reboot") printf '%s\n' "systemctl reboot" ;;
    "Power off") printf '%s\n' "systemctl poweroff" ;;
    *) return 1 ;;
  esac
}

corebrum_power_notify() {
  local summary="$1" body="$2"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send --app-name=Corebrum "$summary" "$body" || true
  else
    printf 'corebrum-power-menu: %s\n' "$body" >&2
  fi
}

corebrum_power_refresh() {
  local dir
  dir="$(corebrum_power_data_dir)/applications"
  mkdir -p "$dir"
  cat >"${dir}/corebrum-power.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=System
GenericName=System
Comment=Log out, reboot, or power off
Keywords=power;sign out;shutdown;poweroff;logout;reboot;sleep;suspend;
Exec=/usr/local/bin/corebrum-power-menu open
Icon=system-shutdown
Terminal=false
Categories=System;
StartupNotify=false
EOF
  rm -f "${dir}/corebrum-power-action-sleep.desktop"
  if corebrum_power_sleep_offered; then
    cat >"${dir}/corebrum-power-action-sleep.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Sleep
GenericName=Sleep
Keywords=sleep;suspend;
Comment=Lock and suspend. USB cameras may need a restart after wake.
Exec=/usr/local/bin/corebrum-power-menu launch sleep
Icon=system-suspend
Terminal=false
Categories=System;
StartupNotify=false
NoDisplay=true
EOF
  fi
  # Hidden leaves so Super+Space can match reboot without opening System first.
  cat >"${dir}/corebrum-power-action-logout.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Log out
GenericName=Log out
Keywords=logout;sign out;exit;
Comment=System
Exec=/usr/local/bin/corebrum-power-menu launch logout
Icon=system-log-out
Terminal=false
Categories=System;
StartupNotify=false
NoDisplay=true
EOF
  cat >"${dir}/corebrum-power-action-reboot.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Reboot
GenericName=Reboot
Keywords=reboot;restart;
Comment=System
Exec=/usr/local/bin/corebrum-power-menu launch reboot
Icon=system-reboot
Terminal=false
Categories=System;
StartupNotify=false
NoDisplay=true
EOF
  cat >"${dir}/corebrum-power-action-poweroff.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Power off
GenericName=Power off
Keywords=poweroff;shutdown;power off;
Comment=System
Exec=/usr/local/bin/corebrum-power-menu launch poweroff
Icon=system-shutdown
Terminal=false
Categories=System;
StartupNotify=false
NoDisplay=true
EOF
}

corebrum_power_action_label() {
  case "$1" in
    sleep | Sleep) printf 'Sleep\n' ;;
    logout | "Log out") printf 'Log out\n' ;;
    reboot | Reboot) printf 'Reboot\n' ;;
    poweroff | "Power off") printf 'Power off\n' ;;
    *) return 1 ;;
  esac
}

# Prints the confirm lines when the stub has not chosen yet.
# Returns 0 when the operator confirmed the same row.
corebrum_power_ask() {
  local choice="$1" confirm prompt width
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 && -z "${COREBRUM_POWER_CONFIRM:-}" ]]; then
    corebrum_power_confirm_lines "$choice"
    return 2
  fi
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 ]]; then
    confirm="$COREBRUM_POWER_CONFIRM"
  else
    prompt="${choice}?  "
    width=28
    if [[ "$choice" == "Sleep" ]]; then
      corebrum_power_notify "Sleep" "USB cameras often need a restart after wake."
      prompt="Sleep? Cameras may need a restart.  "
      width=52
    fi
    confirm="$(corebrum_power_confirm_lines "$choice" | fuzzel \
      --config /etc/corebrum/fuzzel/fuzzel.ini \
      --dmenu \
      --prompt "$prompt" \
      --width "$width" \
      --lines 2)" || return 2
  fi
  [[ "$confirm" == "$choice" ]]
}

corebrum_power_launch() {
  local choice
  choice="$(corebrum_power_action_label "$1")" || corebrum_power_die "unknown power choice"
  corebrum_power_command "$choice" >/dev/null || corebrum_power_die "unknown power choice"
  corebrum_power_ask "$choice" || return 0
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 ]]; then
    corebrum_power_command "$choice"
    return 0
  fi
  corebrum_power_run "$choice"
}

corebrum_power_run() {
  local action="$1" sleep_cmd
  case "$action" in
    "Sleep")
      sleep_cmd="$(corebrum_power_sleep_cmd)" || corebrum_power_die "sleep command is not installed"
      "$sleep_cmd" now || corebrum_power_notify "Sleep" "Could not sleep."
      ;;
    "Log out")
      if ! command -v swaymsg >/dev/null 2>&1; then
        corebrum_power_notify "Log out" "swaymsg is not available."
        return 1
      fi
      swaymsg exit || corebrum_power_notify "Log out" "Could not leave the session."
      ;;
    "Reboot")
      systemctl reboot || corebrum_power_notify "Reboot" "Could not reboot."
      ;;
    "Power off")
      systemctl poweroff || corebrum_power_notify "Power off" "Could not power off."
      ;;
    *)
      corebrum_power_die "unknown power choice"
      ;;
  esac
}

corebrum_power_open() {
  local choice
  local -a rows
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 && -z "${COREBRUM_POWER_CHOICE:-}" ]]; then
    corebrum_power_lines
    return 0
  fi
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 ]]; then
    choice="$COREBRUM_POWER_CHOICE"
  else
    mapfile -t rows < <(corebrum_power_lines)
    choice="$(printf '%s\n' "${rows[@]}" | fuzzel \
      --config /etc/corebrum/fuzzel/fuzzel.ini \
      --dmenu \
      --prompt 'Power  ' \
      --width 28 \
      --lines "${#rows[@]}")" || return 0
  fi
  [[ -n "$choice" ]] || return 0
  corebrum_power_command "$choice" >/dev/null || corebrum_power_die "unknown power choice"
  corebrum_power_ask "$choice" || return 0
  if [[ "${COREBRUM_POWER_STUB:-0}" == 1 ]]; then
    corebrum_power_command "$choice"
    return 0
  fi
  corebrum_power_run "$choice"
}

usage() {
  cat <<'EOF'
Usage: corebrum-power-menu refresh|open|launch ACTION|lines|data-dir
EOF
}

cmd="${1:-}"
case "$cmd" in
  refresh) corebrum_power_refresh ;;
  open) corebrum_power_open ;;
  launch) corebrum_power_launch "${2:-}" ;;
  lines) corebrum_power_lines ;;
  data-dir) corebrum_power_data_dir ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
    exit 1
    ;;
esac
