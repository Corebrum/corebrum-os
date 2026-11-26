# 0141. Jetson VIO with Isaac cuVSLAM and IMU RealSense

Date: 2026-11-26
Status: Accepted; D1-ref and D2-ref pending lab validation

## Context

The Jetson reference kit (decision 0136) uses dead-reckon motor `/odom` for teleop and RTAB-Map visual odometry inside the mapping stack. Encoder wheel odom is Firmata-only. Operators want mapping and Nav2 to use **visual-inertial odometry** instead of motor dead reckoning. The default robotics compute remains **NVIDIA Jetson Orin and Thor** with **RealSense cameras that include an IMU** (D435i, D455, D456). A future **D585** may ship SDK-delivered VIO; that path is deferred until hardware and SDK pins exist.

Mac and generic x86 hosts may run Corebrum OS for development; **VIO acceptance is recorded on Jetson only**, not on Mac.

## Decision

- **Primary odom on Jetson mapping stacks:** external **VIO** (Isaac ROS **cuVSLAM**) publishes `/odom` and `odom` → `base_link`. Motor `synapse start motors` does not publish primary odom when `odomSource` is `vio` (Cloud remote `start_motors` omits `--odom` for the same robot record).
- **Jetson VIO backend:** `isaac_cuvslam` only for v1. OpenVINS is not a Corebrum default; Pi and x86 may document it later outside this decision.
- **Camera requirement:** VIO requires a RealSense **with IMU** (D435i minimum; D455/D456 preferred on reference kits). A non-IMU D435 remains valid for depth-only skills, not for VIO acceptance.
- **Mapping stack:** RTAB-Map + Nav2 still come from `corebrum install ros --mapping`. Apt packages for optional fusion (`robot_localization`) come from `corebrum install ros --vio`. Isaac ROS itself is **operator-installed** on the Jetson (documented in `docs/installation/jetson-vio.md`); corebrum-os does not apt-install Isaac.
- **Hardware manifests:** `jetson-orin-2wd-jetgpio` and `jetson-thor-2wd-jetgpio` declare `mapping_odom: vio`, `vio_backend: isaac_cuvslam`, and a `camera_profile`.
- **Acceptance tiers:** **D1-ref** = stable VIO odom on Jetson + IMU camera; **D2-ref** = `synapse up real --map` with VIO odom + navigate mission (replaces pending D-ref in 0136 when recorded). **D585-ref** deferred.
- **Cross-repo checklist:** `docs/acceptance/jetson-vio-cross-repo.md` is the canonical tracker; Synapse hosts detailed D1/D2 steps under `docs/acceptance/`.

## Consequences

- Synapse owns embodiment keys (`odomSource`, `vioBackend`, `cameraProfile`), VIO bringup scripts, and mapping env (`SYNAPSE_VIO_ODOM`).
- corebrum-os adds optional `--vio`, doctor hints, menus, preflight validation, and version skeleton `manifests/versions/jetson-vio.txt`.
- Corebrum Cloud stores optional `odomSource` / `vioBackend` / `cameraProfile` on robot records.
- Website copy distinguishes validated B/C-ref from in-progress VIO until D1/D2 pass.
- Legacy RTAB-Map internal visual odom remains available when `odomSource` is `rtabmap_visual` (default for existing configs until embodiment setup).