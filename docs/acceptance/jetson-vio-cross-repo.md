# Jetson VIO cross-repo acceptance

Cross-repo VIO work ships in **Synapse**, **corebrum-os**, **corebrum-cloud**, and **corebrum-website**. Commits land on each repo’s **master** branch. Track progress here.

**Decision:** [0141-jetson-vio-isaac.md](../decisions/0141-jetson-vio-isaac.md)

**Hardware target:** Jetson AGX Orin or Jetson AGX Thor + RealSense **D455 or D456** (IMU enabled). Mac/x86 is dev-only for VIO acceptance.

**VIO backend (Jetson v1):** Isaac ROS **cuVSLAM** only.

## Prerequisites

- [ ] Ubuntu 24.04 on Jetson with Corebrum desktop or server + ROS 2 (Jazzy)
- [ ] `sudo corebrum install ros` and `sudo corebrum install ros --mapping`
- [ ] `sudo corebrum install ros --vio` (apt slice; Isaac installed separately)
- [ ] RealSense D435i / D455 / D456 connected on USB3
- [ ] Isaac ROS Visual SLAM / cuVSLAM per [jetson-vio.md](../installation/jetson-vio.md)
- [ ] JETGPIO + reference wiring per [jetson-robot.md](../installation/jetson-robot.md)

## Phase 0 — Documents and manifests

### corebrum-os

- [x] `docs/decisions/0141-jetson-vio-isaac.md`
- [x] This checklist
- [x] `manifests/hardware/jetson-orin-2wd-jetgpio.yaml` — `mapping_odom: vio`
- [x] `manifests/hardware/jetson-thor-2wd-jetgpio.yaml`
- [x] `manifests/versions/jetson-vio.txt` (skeleton pins)
- [x] `docs/installation/jetson-vio.md`
- [x] Update `docs/decisions/0136-jetson-reference-embodiment.md` tier names

### synapse

- [x] `docs/acceptance/jetson-d1-vio-ref.md`
- [x] `docs/acceptance/jetson-d2-navigate-ref.md`
- [x] `docs/mapping.md` — odom modes table
- [x] `docs/hardware.md` — IMU camera notes

### corebrum-cloud / corebrum-website

- [x] Server defaults + `remoteMotors` (Cloud)
- [x] Website copy (Orin + Thor, VIO in progress)

## Phase 1 — Synapse runtime

- [x] `odomSource` / `vioBackend` / `cameraProfile` in embodiment configstore
- [x] `synapse embodiment setup` camera + odom wizard
- [x] Motors: `--no-odom` when `odomSource=vio`
- [x] `scripts/start_vio.sh` + `synapse start vio` / `stop vio`
- [x] `SYNAPSE_VIO_ODOM` in `scripts/start_mapping.sh`
- [x] `synapse up real --map` honors saved `odomSource`
- [x] `synapse doctor` — Isaac workspace hint when `odomSource=vio`
- [x] Unit tests for embodiment prefs (`motor-drive.test.ts`)

## Phase 2 — corebrum-os install and UX

- [x] `corebrum install ros --vio`
- [x] `manifests/packages/ros-vio-jazzy.txt` / `ros-vio-lyrical.txt`
- [x] `corebrum doctor` VIO hints on Tegra
- [x] Super+Space ROS → VIO stack install
- [x] Super+Space Synapse → VIO start/stop
- [x] `scripts/validate/jetson-vio-preflight.sh`
- [x] Getting Started pages updated (`physical-ai`, `realsense`, `mission`, `ros`, `synapse`)
- [x] `docs/installation/ros.md` — `--vio` slice

## Phase 3 — corebrum-cloud

- [x] Firestore fields `odomSource`, `vioBackend`, `cameraProfile` (PATCH/POST + Jetson defaults)
- [x] `remoteMotors.js` omits `--odom` when `odomSource === 'vio'`
- [x] `remoteMotors.test.js` cases
- [ ] Robots portal UI for odom fields (server defaults on new Orin/Thor robots; UI optional)

## Phase 4 — corebrum-website

- [x] Reference kit: IMU RealSense, Orin + Thor
- [x] VIO validation status (in progress until D1/D2 pass)
- [x] No Mac VIO claims

## D1-ref — VIO odom only

See Synapse [jetson-d1-vio-ref.md](https://github.com/Corebrum/corebrum-synapse/blob/main/docs/acceptance/jetson-d1-vio-ref.md).

| Check | Result | Date | Host |
|-------|--------|------|------|
| `/odom` rate stable ≥ 10 min | pending | | |
| Single `odom` → `base_link` TF | pending | | |
| Wheel slip does not corrupt VIO pose | pending | | |

**Automated pre-check (no motion):**

```bash
bash scripts/validate/jetson-vio-preflight.sh
```

## D2-ref — Map + navigate with VIO

See Synapse [jetson-d2-navigate-ref.md](https://github.com/Corebrum/corebrum-synapse/blob/main/docs/acceptance/jetson-d2-navigate-ref.md).

| Check | Result | Date | Host |
|-------|--------|------|------|
| `synapse up real --map` with VIO primary odom | pending | | |
| `/map` publishes; save place / navigate | pending | | |
| Cloud click-to-navigate or `navigate_to` | pending | | |

## Regression

- [ ] B-ref and C-ref still pass (`scripts/validate/jetson-b-ref.sh`, Cloud teleop)
- [ ] `synapse up real` without `--map` unchanged for non-VIO users

## Commit log (master)

| Repo | Phase | Commit | Date |
|------|-------|--------|------|
| corebrum-os | 0–2 | (record after commit) | 2026-11-26 |
| synapse | 0–1 | (record after commit) | 2026-11-26 |
| corebrum-cloud | 3 | (record after commit) | 2026-11-26 |
| corebrum-website | 4 | (record after commit) | 2026-11-26 |

## Phase 6 — D585 / RealSense SDK VIO (deferred)

No implementation until D585 hardware and a pinned RealSense SDK VIO build exist (~Q1 2027 public expectation).

When available:

- [ ] `vio_backend: realsense_sdk` in embodiment and Cloud
- [ ] Hardware manifest for D585 + Thor
- [ ] Re-run D1-ref and D2-ref
- [ ] Update `manifests/versions/jetson-vio.txt` with SDK pin

OpenVINS on Pi/x86 remains **out of v1 scope**; may be documented later as an operator-owned alternate.