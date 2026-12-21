# Jetson visual-inertial odometry (Isaac cuVSLAM)

VIO on the reference Jetson kits uses **NVIDIA Isaac ROS Visual SLAM (cuVSLAM)** with a **RealSense camera that has an IMU** (D435i, D455, or D456). Corebrum Synapse starts and stops VIO; Corebrum OS installs optional apt packages only.

This is **not** part of `sudo corebrum install ros`. It is optional alongside mapping:

```bash
sudo corebrum install ros --mapping
sudo corebrum install ros --vio
```

Isaac ROS itself is **operator-installed** on the Jetson following NVIDIA’s release notes for your JetPack version. Pins and lab validation are recorded in `manifests/versions/jetson-vio.txt`.

## Camera

- **Required for VIO:** D435i, D455, or D456 (IMU streams enabled in `realsense2_camera`).
- **Not sufficient:** D435 without IMU — depth skills still work; use RTAB-Map visual odom or wheel odom instead.
- **JetPack HID:** some NVIDIA JetPack kernels omit the HID sensor hub driver. A D435i can enumerate while its IMU streams stay unavailable. Corebrum does not ship a kernel or that driver.

## Synapse embodiment

```bash
synapse embodiment setup
```

Choose **odom source: vio**, **vio backend: isaac_cuvslam**, and your **camera profile**.

```bash
synapse start vio          # cuVSLAM + RealSense stereo-inertial
synapse start motors         # no wheel /odom when odomSource is vio
synapse up real --map        # RTAB-Map + Nav2 consume external /odom
```

## Isaac ROS (operator)

1. Install JetPack / L4T matching your Orin or Thor board.
2. Install ROS 2 Jazzy from `corebrum install ros`.
3. Follow NVIDIA Isaac ROS Visual SLAM documentation for RealSense stereo-inertial mode on Jetson.
4. Set `ISAAC_ROS_WS` (or equivalent) in the environment before `synapse start vio` if your workspace path is non-default.

Synapse `scripts/start_vio.sh` sources your ROS distro and Isaac workspace, launches RealSense with IMU, then starts cuVSLAM. Update that script’s workspace paths when your lab pins a specific Isaac release in `manifests/versions/jetson-vio.txt`.

## Validation

- Preflight (no motion): `bash scripts/validate/jetson-vio-preflight.sh`
- Full acceptance: [jetson-vio-cross-repo.md](../acceptance/jetson-vio-cross-repo.md)

## D585 (future)

RealSense D585 may ship SDK-delivered VIO over time. Until a version is pinned in `manifests/versions/jetson-vio.txt`, stay on D455/D456 + Isaac on Jetson.