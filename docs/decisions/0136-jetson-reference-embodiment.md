# 0136. Jetson reference embodiment

Date: 2026-11-15
Status: Accepted; B-ref and C-ref passed on physical Jetson Orin kit (2026-11-16); D1/D2 VIO mapping pending (see 0141)

## Context

Corebrum OS integrates ROS 2, RealSense, Corebrum Synapse, and Corebrum Cloud. Synapse ships differential motor controllers (Pi GPIO, Firmata, Jetson JETGPIO), optional RTAB-Map + Nav2 mapping, and Cloud teleop. Operators need one documented reference kit and OS surfaces that match Synapse defaults.

## Decision

- **Reference kit:** Jetson Tegra + L298N + RealSense, native GPIO via JETGPIO (pins 16,18,22,26), cmd_vel dead-reckon odom, visual odom for mapping.
- **Synapse** auto-selects `jetson` motor backend on Tegra (Cloud portal `motorBackend` and `-b` overrides remain).
- **corebrum-os** optional mapping stack: `corebrum install ros --mapping` and Super+Space ROS → Mapping stack install; not in default `corebrum install ros`.
- **Hardware manifests** under `manifests/hardware/` (`jetson-orin-2wd-jetgpio`, Pi, Firmata alternates).
- **Corebrum Cloud** defaults new robots to Jetson Orin Nano, stores `motorBackend`, and builds remote `start_motors` CLI from the robot record.
- **Acceptance tiers:** B-ref = motors + cmd_vel on Orin; C-ref = Cloud teleop; **D1-ref** = VIO odom on Jetson + IMU RealSense; **D2-ref** = mapping + navigate with VIO (supersedes the earlier single D-ref intent). See decision 0141 and `docs/acceptance/jetson-vio-cross-repo.md`.

## Hardware acceptance (2026-11-16)

Operator validation on a Jetson Orin reference build:

- **B-ref (pass):** L298N wired from **native Tegra GPIO** (JETGPIO), **no Arduino**; pins **16,18,22,26**; `synapse start motors` / cmd_vel motion on a differential base.
- **C-ref (pass):** Drive demonstrated via **Corebrum Cloud teleop** after `synapse connect` (operator demo video).
- **D1-ref (pending):** Isaac cuVSLAM `/odom` on Jetson + D455/D456 (decision 0141).
- **D2-ref (pending):** RTAB-Map + Nav2 + navigate with VIO primary odom.

## Consequences

- Website copy uses **“validated on”** the reference Orin for GPIO drive and Cloud teleop (2026-11-16); mapping remains optional until D-ref.
- Encoder odom stays Firmata-only. Jetson reference mapping targets **VIO** (`vio_backend: isaac_cuvslam` in hardware manifests). Legacy RTAB-Map internal visual odom and `--wheel-odom` remain Synapse options.
- Embodiment logic remains in Synapse; corebrum-os installs packages and exposes menus/doctor hints.
- Super+Space Synapse **Robot: Drive setup** runs `synapse embodiment setup` (local configstore + optional Cloud PATCH).