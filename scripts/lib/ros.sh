#!/usr/bin/env bash
# Phase 5 ROS 2 Jazzy and Zenoh helpers. Source this file; do not execute it.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  echo "source scripts/lib/ros.sh from another script" >&2
  exit 1
fi

# shellcheck source=log.sh
source "${COREBRUM_ROOT}/scripts/lib/log.sh"
# shellcheck source=system.sh
source "${COREBRUM_ROOT}/scripts/lib/system.sh"
# shellcheck source=files.sh
source "${COREBRUM_ROOT}/scripts/lib/files.sh"
# shellcheck source=manifest.sh
source "${COREBRUM_ROOT}/scripts/lib/manifest.sh"
# shellcheck source=preflight.sh
source "${COREBRUM_ROOT}/scripts/lib/preflight.sh"
# shellcheck source=../ros/ros-env.sh
source "${COREBRUM_ROOT}/scripts/ros/ros-env.sh"
# shellcheck source=zenoh-fleet.sh
source "${COREBRUM_ROOT}/scripts/lib/zenoh-fleet.sh"

# Open Robotics key shipped in ros2-apt-source 1.3.0. The same key signs Noble and Resolute.
COREBRUM_ROS_KEY_FINGERPRINT="C1CF6E31E6BADE8868B172B4F42ED6FBAB17C654"
COREBRUM_ROS_APT_URL=""
COREBRUM_ROS_APT_SHA256=""
COREBRUM_ROS_DISTRO=""
COREBRUM_ROS_CODENAME=""
COREBRUM_ROS_KEYRING="/usr/share/keyrings/ros2-archive-keyring.gpg"
COREBRUM_ROS_SOURCES="/etc/apt/sources.list.d/ros2.sources"
COREBRUM_UBUNTU_UPDATES_NAME="corebrum-ubuntu-updates.sources"
COREBRUM_ROS_RMW="/etc/corebrum/ros/rmw"
COREBRUM_ROS_PROFILE="/etc/profile.d/corebrum-ros.sh"
COREBRUM_ROS_UNIT="corebrum-zenoh-router.service"
COREBRUM_ROS_TILE='ROS|kitty /usr/local/bin/corebrum-ros-shell'
# Eclipse Zenoh 1.10.2 is the client pin shared with Cortex and Synapse.
COREBRUM_ZENOH_CLI_ROOT="/opt/corebrum/zenoh-cli"
COREBRUM_ZENOH_CLI_BIN="/usr/local/bin/zenoh"
COREBRUM_ZENOH_CLI_LIB="eclipse-zenoh==1.10.2"
COREBRUM_ZENOH_CLI_TOOL="zenoh-cli==0.7.0"

corebrum_ros_distro_for_codename() {
  case "$1" in
    noble) printf 'jazzy\n' ;;
    resolute) printf 'lyrical\n' ;;
    *) return 1 ;;
  esac
}

corebrum_ros_select_release() {
  local version_id
  COREBRUM_ROS_CODENAME="$(corebrum_read_os_release_field /etc/os-release VERSION_CODENAME || true)"
  COREBRUM_ROS_DISTRO="$(corebrum_ros_distro_for_codename "$COREBRUM_ROS_CODENAME" || true)"
  if [[ -z "$COREBRUM_ROS_DISTRO" ]]; then
    corebrum_die "no ROS 2 release is selected for Ubuntu ${COREBRUM_ROS_CODENAME:-unknown}"
  fi
  version_id="$(corebrum_read_os_release_field /etc/os-release VERSION_ID || true)"
  case "$COREBRUM_ROS_CODENAME" in
    noble)
      COREBRUM_ROS_APT_URL="https://github.com/ros-infrastructure/ros-apt-source/releases/download/1.3.0/ros2-apt-source_1.3.0.noble_all.deb"
      COREBRUM_ROS_APT_SHA256="f31d84adf5054c7d60ded0e82c0f776a77ea33af53d08f40b9ad7c94cca55296"
      ;;
    resolute)
      COREBRUM_ROS_APT_URL="https://github.com/ros-infrastructure/ros-apt-source/releases/download/1.3.0/ros2-apt-source_1.3.0.resolute_all.deb"
      COREBRUM_ROS_APT_SHA256="e70bc980395f4a3b366b9c5e7f8f9b4d63a4064fb115f6ff3bc52f7faa02ef69"
      ;;
    *)
      corebrum_die "no ROS apt source package is pinned for ${COREBRUM_ROS_CODENAME}"
      ;;
  esac
  corebrum_log "ROS 2 ${COREBRUM_ROS_DISTRO} for Ubuntu ${COREBRUM_ROS_CODENAME} (${version_id:-unknown})"
}

corebrum_ros_manifest_path() {
  case "$1" in
    jazzy) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros.txt" ;;
    lyrical) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros-lyrical.txt" ;;
    *) return 1 ;;
  esac
}

corebrum_ros_mapping_manifest_path() {
  case "$1" in
    jazzy) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros-mapping-jazzy.txt" ;;
    lyrical) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros-mapping-lyrical.txt" ;;
    *) return 1 ;;
  esac
}

corebrum_ros_vio_manifest_path() {
  case "$1" in
    jazzy) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros-vio-jazzy.txt" ;;
    lyrical) printf '%s\n' "${COREBRUM_ROOT}/manifests/packages/ros-vio-lyrical.txt" ;;
    *) return 1 ;;
  esac
}

corebrum_ros_mapping_packages_installed() {
  local distro="$1"
  local nav2="ros-${distro}-navigation2"
  corebrum_ros_select_release 2>/dev/null || return 1
  distro="${COREBRUM_ROS_DISTRO:-$distro}"
  nav2="ros-${distro}-navigation2"
  if command -v dpkg-query >/dev/null 2>&1; then
    dpkg-query -W -f='${Status}' "$nav2" 2>/dev/null | grep -q 'install ok installed'
    return $?
  fi
  return 1
}

corebrum_ros_install_mapping_stack() {
  local manifest
  local -a packages=()
  corebrum_ros_select_release
  manifest="$(corebrum_ros_mapping_manifest_path "$COREBRUM_ROS_DISTRO")"
  [[ -f "$manifest" ]] || corebrum_die "missing mapping manifest ${manifest}"
  corebrum_log "installing RTAB-Map + Nav2 mapping stack for ${COREBRUM_ROS_DISTRO}"
  corebrum_load_manifest "$manifest" packages
  corebrum_apt_install "${packages[@]}"
  corebrum_log "mapping stack packages installed"
}

corebrum_ros_vio_packages_installed() {
  local distro="$1"
  local pkg
  corebrum_ros_select_release 2>/dev/null || return 1
  distro="${COREBRUM_ROS_DISTRO:-$distro}"
  pkg="ros-${distro}-robot-localization"
  if command -v dpkg-query >/dev/null 2>&1; then
    dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed'
    return $?
  fi
  return 1
}

corebrum_ros_install_vio_stack() {
  local manifest
  local -a packages=()
  corebrum_ros_select_release
  manifest="$(corebrum_ros_vio_manifest_path "$COREBRUM_ROS_DISTRO")"
  [[ -f "$manifest" ]] || corebrum_die "missing VIO manifest ${manifest}"
  corebrum_log "installing optional VIO apt packages for ${COREBRUM_ROS_DISTRO}"
  corebrum_load_manifest "$manifest" packages
  corebrum_apt_install "${packages[@]}"
  corebrum_log "VIO apt packages installed (Isaac ROS is operator-installed — see docs/installation/jetson-vio.md)"
}

corebrum_ros_require_fingerprint() {
  local key="$1" fingerprint
  [[ -f "$key" ]] || corebrum_die "missing ROS keyring ${key}"
  fingerprint="$(gpg --batch --show-keys --with-colons "$key" | awk -F: '/^fpr:/ { print $10; exit }' || true)"
  if [[ "$fingerprint" != "$COREBRUM_ROS_KEY_FINGERPRINT" ]]; then
    corebrum_die "ROS apt key fingerprint ${fingerprint:-missing} does not match ${COREBRUM_ROS_KEY_FINGERPRINT}"
  fi
}

corebrum_ros_apt_root() {
  printf '%s\n' "${COREBRUM_APT_ROOT:-/etc/apt}"
}

corebrum_ros_text_has_token() {
  local file="$1" token="$2"
  [[ -f "$file" ]] || return 1
  grep -q -F -- "$token" "$file"
}

corebrum_ros_suite_present() {
  local token="$1" root file
  root="$(corebrum_ros_apt_root)"
  if corebrum_ros_text_has_token "${root}/sources.list" "$token"; then
    return 0
  fi
  for file in "${root}/sources.list.d"/*; do
    if corebrum_ros_text_has_token "$file" "$token"; then
      return 0
    fi
  done
  return 1
}

# Print the URI, component list, and Signed-By path from the deb822 stanza
# whose Suites field contains the exact Ubuntu codename.
corebrum_ros_release_source_fields() {
  local file="$1" codename="$2"
  awk -v codename="$codename" '
    function emit() {
      if (exact && uri != "" && components != "" && signed != "") {
        print uri
        print components
        print signed
        found = 1
      }
      exact = 0
      uri = ""
      components = ""
      signed = ""
    }
    /^[[:space:]]*$/ { emit(); next }
    /^[[:space:]]*#/ { next }
    $1 == "Suites:" {
      exact = 0
      for (i = 2; i <= NF; i++) if ($i == codename) exact = 1
      next
    }
    $1 == "URIs:" { uri = $2; next }
    $1 == "Components:" {
      components = $2
      for (i = 3; i <= NF; i++) components = components " " $i
      next
    }
    $1 == "Signed-By:" { signed = $2; next }
    END { emit(); if (!found) exit 1 }
  ' "$file"
}

corebrum_ros_require_suites() {
  local root sources updates dest uri components signed work
  local -a fields=()
  [[ -n "$COREBRUM_ROS_CODENAME" ]] || corebrum_ros_select_release
  root="$(corebrum_ros_apt_root)"
  sources="${root}/sources.list.d/ubuntu.sources"
  updates="${COREBRUM_ROS_CODENAME}-updates"
  if ! corebrum_ros_suite_present "universe"; then
    corebrum_die "Ubuntu sources must include universe before ROS 2. Not editing ${sources}"
  fi
  if corebrum_ros_suite_present "$updates"; then
    corebrum_log "Ubuntu sources include ${updates} and universe"
    return 0
  fi
  [[ -f "$sources" ]] || corebrum_die "Ubuntu sources must include ${updates} before ROS 2. Not editing ${sources}"
  if ! mapfile -t fields < <(corebrum_ros_release_source_fields "$sources" "$COREBRUM_ROS_CODENAME"); then
    corebrum_die "could not read the ${COREBRUM_ROS_CODENAME} source from ${sources}. Not editing ${sources}"
  fi
  uri="${fields[0]:-}"
  components="${fields[1]:-}"
  signed="${fields[2]:-}"
  [[ -n "$uri" && -n "$components" && -n "$signed" ]] || corebrum_die "could not read the ${COREBRUM_ROS_CODENAME} source from ${sources}. Not editing ${sources}"
  dest="${root}/sources.list.d/${COREBRUM_UBUNTU_UPDATES_NAME}"
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: write ${dest} for ${updates} (${components}); not editing ${sources}"
    corebrum_log "Ubuntu sources include ${updates} and universe"
    return 0
  fi
  work="$(mktemp)"
  cat >"$work" <<EOF
# Managed by Corebrum OS. The Ubuntu image shipped without ${updates}.
# ubuntu.sources is left unchanged.
Types: deb
URIs: ${uri}
Suites: ${updates}
Components: ${components}
Signed-By: ${signed}
EOF
  corebrum_install_file "$work" "$dest" 644
  rm -f "$work"
  corebrum_log "Ubuntu sources include ${updates} and universe"
}

corebrum_ros_install_apt_source() {
  local version work status
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: download ${COREBRUM_ROS_APT_URL}"
    corebrum_log "dry-run: require sha256 ${COREBRUM_ROS_APT_SHA256}"
    corebrum_log "dry-run: require ROS key fingerprint ${COREBRUM_ROS_KEY_FINGERPRINT}"
    corebrum_log "dry-run: dpkg -i ros2-apt-source when it is not already installed"
    corebrum_log "dry-run: require ${COREBRUM_ROS_SOURCES} to point at the ROS apt source"
    return 0
  fi
  [[ -n "$COREBRUM_ROS_APT_URL" ]] || corebrum_ros_select_release
  version="$(dpkg-query -W -f='${Version}' ros2-apt-source 2>/dev/null || true)"
  if [[ -n "$version" ]]; then
    if [[ "$version" != *"$COREBRUM_ROS_CODENAME"* ]]; then
      corebrum_die "ros2-apt-source ${version} does not match Ubuntu ${COREBRUM_ROS_CODENAME}"
    fi
    corebrum_ros_require_fingerprint "$COREBRUM_ROS_KEYRING"
    if [[ ! -L "$COREBRUM_ROS_SOURCES" ]]; then
      corebrum_die "ROS apt source is not linked at ${COREBRUM_ROS_SOURCES}"
    fi
    corebrum_log "ros2-apt-source ${version} is already installed"
    return 0
  fi
  command -v curl >/dev/null 2>&1 || corebrum_die "curl is required to fetch the ROS apt source"
  command -v gpg >/dev/null 2>&1 || corebrum_die "gpg is required to check the ROS apt key"
  work="$(mktemp -d)"
  if ! curl -fsSL -o "${work}/ros2-apt-source.deb" "$COREBRUM_ROS_APT_URL"; then
    rm -rf "$work"
    corebrum_die "could not download the ROS apt source package"
  fi
  if ! echo "${COREBRUM_ROS_APT_SHA256}  ${work}/ros2-apt-source.deb" | sha256sum -c - >/dev/null; then
    rm -rf "$work"
    corebrum_die "ROS apt source package checksum does not match ${COREBRUM_ROS_APT_SHA256}"
  fi
  dpkg-deb -x "${work}/ros2-apt-source.deb" "${work}/root"
  corebrum_ros_require_fingerprint "${work}/root/usr/share/keyrings/ros2-archive-keyring.gpg"
  export DEBIAN_FRONTEND=noninteractive
  corebrum_log "run: dpkg -i ros2-apt-source 1.3.0"
  status=0
  dpkg -i "${work}/ros2-apt-source.deb" || status=$?
  rm -rf "$work"
  [[ "$status" -eq 0 ]] || corebrum_die "dpkg -i ros2-apt-source failed"
  corebrum_ros_require_fingerprint "$COREBRUM_ROS_KEYRING"
  if [[ ! -L "$COREBRUM_ROS_SOURCES" ]]; then
    corebrum_die "ROS apt source is not linked at ${COREBRUM_ROS_SOURCES}"
  fi
}

corebrum_ros_install_rmw_default() {
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: install ${COREBRUM_ROS_RMW} with rmw_zenoh_cpp when that file is absent"
    return 0
  fi
  if [[ -f "$COREBRUM_ROS_RMW" ]]; then
    corebrum_log "keeping existing ${COREBRUM_ROS_RMW}"
    return 0
  fi
  corebrum_install_file "${COREBRUM_ROOT}/config/ros/rmw" "$COREBRUM_ROS_RMW" 644
}

corebrum_ros_router_count() {
  pgrep -c -x rmw_zenohd 2>/dev/null || true
}

corebrum_ros_require_single_router() {
  local count
  count="$(corebrum_ros_router_count)"
  count="${count:-0}"
  if [[ "$count" -gt 1 ]]; then
    corebrum_die "found ${count} rmw_zenohd processes; refusing a second Zenoh router"
  fi
  if [[ "$count" -eq 1 ]] && ! systemctl is-active --quiet "$COREBRUM_ROS_UNIT"; then
    corebrum_die "rmw_zenohd is running outside ${COREBRUM_ROS_UNIT}; refusing to start another router"
  fi
}

corebrum_ros_install_fleet_sync() {
  local unit=corebrum-zenoh-fleet-sync.service
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: install ${unit}, zenoh-fleet sync helper, and sudoers"
    return 0
  fi
  corebrum_install_file \
    "${COREBRUM_ROOT}/config/systemd/${unit}" \
    "/etc/systemd/system/${unit}" \
    644
  corebrum_install_file \
    "${COREBRUM_ROOT}/scripts/desktop/corebrum-zenoh-fleet-sync.sh" \
    /usr/local/bin/corebrum-zenoh-fleet-sync \
    755
  corebrum_install_file \
    "${COREBRUM_ROOT}/config/sudoers.d/corebrum-zenoh-fleet" \
    /etc/sudoers.d/corebrum-zenoh-fleet \
    440
  corebrum_install_file \
    "${COREBRUM_ROOT}/config/systemd/user/corebrum-zenoh-fleet.path" \
    /etc/systemd/user/corebrum-zenoh-fleet.path \
    644
  corebrum_install_file \
    "${COREBRUM_ROOT}/config/systemd/user/corebrum-zenoh-fleet.service" \
    /etc/systemd/user/corebrum-zenoh-fleet.service \
    644
  systemctl daemon-reload
  systemctl enable "${unit}"
  corebrum_log "enabled ${unit} for boot-time zenoh-fleet sync"
}

corebrum_ros_enable_router() {
  local state count
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: systemctl daemon-reload"
    corebrum_log "dry-run: systemctl enable --now ${COREBRUM_ROS_UNIT} when it is not already enabled"
    return 0
  fi
  corebrum_ros_require_single_router
  corebrum_log "run: systemctl daemon-reload"
  systemctl daemon-reload
  state="$(systemctl is-enabled "$COREBRUM_ROS_UNIT" 2>/dev/null || true)"
  if [[ "$state" == "enabled" ]]; then
    corebrum_log "already enabled: ${COREBRUM_ROS_UNIT}"
    systemctl start "$COREBRUM_ROS_UNIT"
  else
    corebrum_state_set_once enabled_zenoh_router 1
    corebrum_log "run: systemctl enable --now ${COREBRUM_ROS_UNIT}"
    systemctl enable --now "$COREBRUM_ROS_UNIT"
  fi
  for _ in $(seq 1 30); do
    count="$(corebrum_ros_router_count)"
    if systemctl is-active --quiet "$COREBRUM_ROS_UNIT" && [[ "${count:-0}" -eq 1 ]]; then
      corebrum_log "Zenoh router is active"
      return 0
    fi
    if [[ "${count:-0}" -gt 1 ]]; then
      corebrum_die "found ${count} rmw_zenohd processes; refusing a second Zenoh router"
    fi
    sleep 0.5
  done
  corebrum_die "Zenoh router did not stay active with one rmw_zenohd process (found ${count:-0}); see journalctl -u ${COREBRUM_ROS_UNIT}"
}

corebrum_ros_init_rosdep() {
  local marker="/etc/ros/rosdep/sources.list.d/20-default.list"
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: rosdep init when ${marker} is absent"
    corebrum_log "dry-run: not running rosdep update"
    return 0
  fi
  if [[ -f "$marker" ]]; then
    corebrum_log "rosdep already initialized"
    return 0
  fi
  command -v rosdep >/dev/null 2>&1 || corebrum_die "rosdep is not installed"
  corebrum_log "run: rosdep init"
  rosdep init
}

corebrum_ros_install_tile() {
  local tiles="/etc/corebrum/dashboard/tiles.conf"
  if [[ ! -f "$tiles" ]]; then
    corebrum_log "app grid is not installed; not adding a ROS tile"
    return 0
  fi
  if grep -qxF "$COREBRUM_ROS_TILE" "$tiles"; then
    corebrum_log "unchanged: ROS tile in ${tiles}"
    return 0
  fi
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: append ROS tile to ${tiles}"
    return 0
  fi
  corebrum_backup_file "$tiles"
  printf '%s\n' "$COREBRUM_ROS_TILE" >>"$tiles"
  corebrum_log "appended ROS tile to ${tiles}"
}

corebrum_ros_remove_tile() {
  local tiles="/etc/corebrum/dashboard/tiles.conf" filtered
  if [[ ! -f "$tiles" ]] || ! grep -qxF "$COREBRUM_ROS_TILE" "$tiles"; then
    return 0
  fi
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: remove ROS tile from ${tiles}"
    return 0
  fi
  corebrum_backup_file "$tiles"
  filtered="$(mktemp)"
  grep -vxF "$COREBRUM_ROS_TILE" "$tiles" >"$filtered" || true
  mv "$filtered" "$tiles"
  corebrum_log "removed ROS tile from ${tiles}"
}

corebrum_ros_install_distro_file() {
  local work
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: install /etc/corebrum/ros/distro with ${COREBRUM_ROS_DISTRO}"
    return 0
  fi
  work="$(mktemp)"
  printf '%s\n' "$COREBRUM_ROS_DISTRO" >"$work"
  corebrum_install_file "$work" /etc/corebrum/ros/distro 644
  rm -f "$work"
}

corebrum_ros_zenoh_cli_ready() {
  local pip="${COREBRUM_ZENOH_CLI_ROOT}/bin/pip" lib="" tool=""
  [[ -x "$pip" ]] || return 1
  lib="$("$pip" show eclipse-zenoh 2>/dev/null | awk '/^Version:/{ print $2; exit }')"
  tool="$("$pip" show zenoh-cli 2>/dev/null | awk '/^Version:/{ print $2; exit }')"
  [[ "$lib" == "1.10.2" && "$tool" == "0.7.0" ]]
}

corebrum_ros_install_zenoh_cli() {
  local pip="${COREBRUM_ZENOH_CLI_ROOT}/bin/pip"
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: install python3-venv when it is missing"
    corebrum_log "dry-run: python3 -m venv ${COREBRUM_ZENOH_CLI_ROOT}"
    corebrum_log "dry-run: ${pip} install ${COREBRUM_ZENOH_CLI_LIB} ${COREBRUM_ZENOH_CLI_TOOL}"
    corebrum_log "dry-run: install ${COREBRUM_ZENOH_CLI_BIN}"
    return 0
  fi
  if ! dpkg-query -W -f='${Status}' python3-venv 2>/dev/null | grep -q 'install ok installed'; then
    corebrum_apt_install python3-venv
  fi
  if corebrum_ros_zenoh_cli_ready; then
    corebrum_log "Zenoh CLI ${COREBRUM_ZENOH_CLI_LIB} and ${COREBRUM_ZENOH_CLI_TOOL} already installed"
  else
    mkdir -p "$(dirname "$COREBRUM_ZENOH_CLI_ROOT")"
    if [[ ! -x "$pip" ]]; then
      corebrum_log "run: python3 -m venv ${COREBRUM_ZENOH_CLI_ROOT}"
      python3 -m venv "$COREBRUM_ZENOH_CLI_ROOT"
    fi
    corebrum_log "run: ${pip} install ${COREBRUM_ZENOH_CLI_LIB} ${COREBRUM_ZENOH_CLI_TOOL}"
    "$pip" install --disable-pip-version-check "$COREBRUM_ZENOH_CLI_LIB" "$COREBRUM_ZENOH_CLI_TOOL"
    corebrum_ros_zenoh_cli_ready || corebrum_die "Zenoh CLI install did not leave ${COREBRUM_ZENOH_CLI_LIB} and ${COREBRUM_ZENOH_CLI_TOOL}"
  fi
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/zenoh-cli.sh" "$COREBRUM_ZENOH_CLI_BIN" 755
}

corebrum_phase_ros() {
  local manifest
  local -a packages=()
  corebrum_ros_select_release
  manifest="$(corebrum_ros_manifest_path "$COREBRUM_ROS_DISTRO")"
  corebrum_ros_require_suites
  corebrum_log "not changing existing Netplan files or running netplan apply"
  corebrum_log "not running apt upgrade"
  corebrum_ros_install_apt_source
  corebrum_load_manifest "$manifest" packages
  corebrum_apt_install "${packages[@]}"
  corebrum_ros_install_rmw_default
  corebrum_ros_install_distro_file
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/ros-env.sh" /usr/local/lib/corebrum/ros-env.sh 644
  corebrum_install_file "${COREBRUM_ROOT}/config/ros/profile.sh" "$COREBRUM_ROS_PROFILE" 644
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/with-ros.sh" /usr/local/lib/corebrum/with-ros.sh 755
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/zenoh-router.sh" /usr/local/lib/corebrum/zenoh-router.sh 755
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/zenoh-advertise.sh" /usr/local/lib/corebrum/zenoh-advertise.sh 755
  corebrum_install_file "${COREBRUM_ROOT}/scripts/ros/corebrum-ros-shell.sh" /usr/local/bin/corebrum-ros-shell 755
  corebrum_ros_install_zenoh_cli
  corebrum_install_file \
    "${COREBRUM_ROOT}/config/systemd/corebrum-zenoh-router.service" \
    "/etc/systemd/system/${COREBRUM_ROS_UNIT}" \
    644
  corebrum_ros_install_fleet_sync
  if [[ -e /usr/local/bin/corebrum-session ]]; then
    corebrum_install_file \
      "${COREBRUM_ROOT}/scripts/desktop/corebrum-session.sh" \
      /usr/local/bin/corebrum-session \
      755
  fi
  corebrum_ros_init_rosdep
  corebrum_ros_enable_router
  corebrum_ros_install_tile
  if [[ "${COREBRUM_ROS_MAPPING:-0}" -eq 1 ]]; then
    corebrum_ros_install_mapping_stack
  fi
  if [[ "${COREBRUM_ROS_VIO:-0}" -eq 1 ]]; then
    corebrum_ros_install_vio_stack
  fi
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: exercise ROS topics, services, and actions through the Zenoh router, then restart it"
    corebrum_log "ros profile dry-run complete"
    return 0
  fi
  bash "${COREBRUM_ROOT}/scripts/validate/ros-graph.sh"
  corebrum_log "ros profile install complete"
}

corebrum_uninstall_ros() {
  local path
  if [[ "${DRY_RUN:-0}" -eq 0 && "$(id -u)" -ne 0 ]]; then
    corebrum_die "ros uninstall requires root; pass --dry-run to preview"
  fi
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    corebrum_log "dry-run: systemctl disable --now ${COREBRUM_ROS_UNIT}"
    corebrum_log "dry-run: remove the Corebrum Zenoh unit, profile script, and /etc/corebrum/ros"
    corebrum_log "dry-run: leave ros2-apt-source and the ROS packages installed"
    corebrum_log "dry-run: remove $(corebrum_ros_apt_root)/sources.list.d/${COREBRUM_UBUNTU_UPDATES_NAME} when Corebrum added it"
    corebrum_log "dry-run: remove ${COREBRUM_ZENOH_CLI_BIN} and ${COREBRUM_ZENOH_CLI_ROOT}"
    corebrum_ros_remove_tile
    corebrum_log "ros uninstall dry-run complete"
    return 0
  fi
  systemctl disable --now "$COREBRUM_ROS_UNIT" >/dev/null 2>&1 || corebrum_log "could not disable ${COREBRUM_ROS_UNIT}"
  for path in \
    "/etc/systemd/system/${COREBRUM_ROS_UNIT}" \
    "$COREBRUM_ROS_PROFILE" \
    /usr/local/lib/corebrum/with-ros.sh \
    /usr/local/lib/corebrum/zenoh-router.sh \
    /usr/local/lib/corebrum/ros-env.sh \
    /usr/local/bin/corebrum-ros-shell \
    "$COREBRUM_ZENOH_CLI_BIN" \
    "$COREBRUM_ROS_RMW" \
    /etc/corebrum/ros/distro
  do
    if [[ -e "$path" ]]; then
      corebrum_backup_file "$path"
      rm -f "$path"
      corebrum_log "removed ${path}"
    fi
  done
  if [[ -d "$COREBRUM_ZENOH_CLI_ROOT" ]]; then
    rm -rf "$COREBRUM_ZENOH_CLI_ROOT"
    corebrum_log "removed ${COREBRUM_ZENOH_CLI_ROOT}"
  fi
  rmdir /etc/corebrum/ros 2>/dev/null || true
  path="$(corebrum_ros_apt_root)/sources.list.d/${COREBRUM_UBUNTU_UPDATES_NAME}"
  if [[ -f "$path" ]]; then
    corebrum_backup_file "$path"
    rm -f "$path"
    corebrum_log "removed ${path}"
  fi
  systemctl daemon-reload || true
  corebrum_ros_remove_tile
  corebrum_log "ros uninstall complete; ROS packages and ros2-apt-source were left installed"
}

corebrum_cmd_ros() {
  local sub="${1:-}"
  case "$sub" in
    status)
      corebrum_cmd_ros_status
      ;;
    topics)
      corebrum_cmd_ros_topics
      ;;
    rmw)
      corebrum_cmd_ros_rmw "${2:-}"
      ;;
    "" | -h | --help | help)
      cat <<'EOF'
Usage: corebrum ros status|topics|rmw

  status          Show the ROS distro, RMW, and Zenoh router
  topics          List ROS topics with the selected RMW
  rmw zenoh       Select rmw_zenoh_cpp for new login shells
  rmw fastrtps    Select the Fast DDS fallback for new login shells

rmw writes /etc/corebrum/ros/rmw and needs root. It does not stop the router.
EOF
      [[ -n "$sub" ]] || return 1
      ;;
    *)
      corebrum_die "unknown ros command: ${sub}"
      ;;
  esac
}

corebrum_cmd_ros_status() {
  local rmw="unset" router="inactive" version="" setup="" distro=""
  setup="$(corebrum_ros_setup_file || true)"
  if [[ -n "$setup" ]]; then
    distro="$(basename "$(dirname "$setup")")"
    printf 'ros distro: %s\n' "$distro"
  else
    printf 'ros distro: not installed\n'
  fi
  if [[ -f "$COREBRUM_ROS_RMW" ]]; then
    rmw="$(tr -d '[:space:]' <"$COREBRUM_ROS_RMW")"
  fi
  printf 'rmw: %s\n' "$rmw"
  printf 'domain: %s\n' "${ROS_DOMAIN_ID:-0}"
  router="$(systemctl is-active "$COREBRUM_ROS_UNIT" 2>/dev/null || true)"
  printf 'zenoh router: %s\n' "${router:-inactive}"
  if [[ -n "$distro" ]]; then
    version="$(dpkg-query -W -f='${Version}' "ros-${distro}-rmw-zenoh-cpp" 2>/dev/null || true)"
  fi
  if [[ -n "$version" ]]; then
    printf 'rmw_zenoh_cpp: %s\n' "$version"
  fi
}

corebrum_cmd_ros_topics() {
  local with="${COREBRUM_ROOT}/scripts/ros/with-ros.sh"
  [[ -x "$with" ]] || corebrum_die "ROS 2 is not installed"
  corebrum_ros_setup_file >/dev/null || corebrum_die "ROS 2 is not installed"
  "$with" timeout 15 ros2 topic list
}

corebrum_cmd_ros_rmw() {
  local choice="$1" src
  case "$choice" in
    zenoh)
      src="${COREBRUM_ROOT}/config/ros/rmw"
      ;;
    fastrtps | dds)
      src="${COREBRUM_ROOT}/config/ros/rmw-fastrtps"
      ;;
    *)
      corebrum_die "expected: corebrum ros rmw zenoh|fastrtps"
      ;;
  esac
  if [[ "$(id -u)" -ne 0 ]]; then
    corebrum_die "selecting an RMW requires root"
  fi
  corebrum_install_file "$src" "$COREBRUM_ROS_RMW" 644
  corebrum_log "open a new login shell to use the selected RMW; the Zenoh router is left running"
}

corebrum_cmd_zenoh_advertise() {
  local script="/usr/local/lib/corebrum/zenoh-advertise.sh"
  if [[ ! -x "$script" ]]; then
    script="${COREBRUM_ROOT}/scripts/ros/zenoh-advertise.sh"
  fi
  if [[ "$(id -u)" -ne 0 ]]; then
    sudo -n "$script" "$@"
    return
  fi
  bash "$script" "$@"
}

corebrum_cmd_zenoh() {
  local sub="${1:-}"
  case "$sub" in
    status)
      corebrum_cmd_zenoh_status
      ;;
    peers)
      corebrum_cmd_zenoh_peers
      ;;
    advertise)
      corebrum_cmd_zenoh_advertise "${2:-}"
      ;;
    fleet)
      case "${2:-}" in
        apply)
          corebrum_cmd_zenoh_fleet_apply "${3:-}"
          ;;
        sync)
          corebrum_cmd_zenoh_fleet_sync "${3:-}"
          ;;
        pull)
          corebrum_cmd_zenoh_fleet_pull "${3:-}"
          ;;
        join)
          corebrum_cmd_zenoh_fleet_join "${3:-}"
          ;;
        publish)
          corebrum_cmd_zenoh_fleet_publish "${3:-}"
          ;;
        *)
          corebrum_die "expected: corebrum zenoh fleet apply|sync|pull|join|publish [directory]"
          ;;
      esac
      ;;
    "" | -h | --help | help)
      cat <<'EOF'
Usage: corebrum zenoh status|peers|advertise [tcp/host:port]|fleet <command> [directory]

  status    Show the Corebrum Zenoh router service
  peers     Show the router listen address and this machine's IPv4 addresses
  advertise Publish _corebrum-zenoh._tcp with TXT hub=tcp/host:port for sensor packs
  apply     Apply a zenoh-fleet directory (hub keeps rmw_zenohd, member connects)
  sync      Apply when fleet.json changed (idempotent; used by automation)
  pull      Pull org hub endpoints from Corebrum Cloud into ~/local-fleet (synapse login)
  join      pull + sync — onboard a member robot in one step
  publish   Push local hub fleet.json to Corebrum Cloud (synapse login)

The router address for Cortex is /etc/corebrum/zenoh/router. See docs/installation/ros.md.
EOF
      [[ -n "$sub" ]] || return 1
      ;;
    *)
      corebrum_die "unknown zenoh command: ${sub}"
      ;;
  esac
}

corebrum_cmd_zenoh_status() {
  local active enabled count
  active="$(systemctl is-active "$COREBRUM_ROS_UNIT" 2>/dev/null || true)"
  enabled="$(systemctl is-enabled "$COREBRUM_ROS_UNIT" 2>/dev/null || true)"
  count="$(corebrum_ros_router_count)"
  printf 'unit: %s\n' "$COREBRUM_ROS_UNIT"
  printf 'active: %s\n' "${active:-inactive}"
  printf 'enabled: %s\n' "${enabled:-disabled}"
  printf 'rmw_zenohd processes: %s\n' "${count:-0}"
  printf 'listen: tcp/[::]:7447\n'
  printf 'local sessions connect: tcp/localhost:7447\n'
}

corebrum_cmd_zenoh_peers() {
  corebrum_cmd_zenoh_status
  printf 'addresses:\n'
  ip -4 -o addr show scope global | awk '{ print "  " $2 " " $4 }'
  printf 'A second machine connects its Zenoh sessions to tcp/<one of these addresses>:7447.\n'
}
