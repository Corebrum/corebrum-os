# 0142. RealSense Viewer uses the packaged SDK

Date: 2026-11-18

ROS Jazzy can put its own Viewer and SDK first on the executable and library search paths. On Jetson, this caused Viewer to show 2.59.1 after Updates installed RealSense SDK 2.59.2.

The Corebrum Viewer menu launches /usr/bin/realsense-viewer and puts the RealSense apt package's library directory first for that process. The RealSense ROS action continues to use the ROS environment.

The RealSense menu unit test covers the Viewer entry points. On arm64, ldd confirmed that the Viewer resolves both SDK libraries from the 2.59.2 packages with the ROS environment loaded.