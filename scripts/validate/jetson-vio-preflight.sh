#!/usr/bin/env bash
# Non-destructive VIO pre-checks (no motion). See docs/acceptance/jetson-vio-cross-repo.md.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../lib/hardware.sh
source "${ROOT}/scripts/lib/hardware.sh"
# shellcheck source=../lib/ros.sh
source "${ROOT}/scripts/lib/ros.sh"

echo "==> Jetson VIO preflight"

if ! corebrum_detect_jetson; then
  echo "SKIP: not a Tegra host."
  exit 0
fi

ref_id="$(corebrum_reference_hardware_id)"
echo "    reference hardware id: ${ref_id:-unknown}"

if ! dpkg-query -W -f='${Status}' librealsense2-utils 2>/dev/null | grep -q 'install ok installed'; then
  echo "FAIL: RealSense packages not installed" >&2
  echo "      Super+Space RealSense or corebrum realsense install" >&2
  exit 1
fi

if ! corebrum_ros_mapping_packages_installed jazzy 2>/dev/null && ! corebrum_ros_mapping_packages_installed lyrical 2>/dev/null; then
  echo "FAIL: mapping stack not installed" >&2
  echo "      sudo corebrum install ros --mapping" >&2
  exit 1
fi

if ! corebrum_ros_vio_packages_installed jazzy 2>/dev/null && ! corebrum_ros_vio_packages_installed lyrical 2>/dev/null; then
  echo "WARN: robot_localization not installed (optional fusion)"
  echo "      sudo corebrum install ros --vio"
fi

if ! command -v synapse >/dev/null 2>&1; then
  echo "FAIL: synapse not on PATH" >&2
  exit 1
fi

echo "==> synapse embodiment show"
synapse embodiment show || true

echo "OK: static VIO preflight passed. Install Isaac ROS per docs/installation/jetson-vio.md,"
echo "    then run D1-ref steps in docs/acceptance/jetson-vio-cross-repo.md"