# Corebrum OS



The operating environment for Physical AI. Corebrum OS runs on Ubuntu Server 24.04 LTS and 26.04 LTS, on x86-64 and on ARM64 (aarch64), including Raspberry Pi. It is not a new kernel or a new package manager. Other Ubuntu releases are not supported.

The desktop design was inspired by Omarchy: a keyboard-first tiling session and an app grid. Robotics tools such as ROS 2 (Zenoh RMW), RViz, Gazebo, and Corebrum Synapse are tiles in that grid. Quickshell is not in these Ubuntu archives, so the session uses Sway, Waybar, Fuzzel, and `corebrum-grid`. Sway comes from the Ubuntu archive. ROS 2 is Jazzy on Ubuntu 24.04 and Lyrical Luth on Ubuntu 26.04. Both releases lock with gtklock: the Corebrum logo, a password field, and Unlock. Ubuntu 24.04 builds gtklock 4 because the archive package cannot lock Sway.

AI Agents are built into the OS. [Corebrum Synapse](https://corebrum.com/synapse) gives those agents full control over their own ROS-powered bodies, including eyes, wheels, legs, arms, propellers, and more.

Original Corebrum code in this repository is under the MIT license in `LICENSE`. Third-party components keep their own licenses. The MIT choice is subject to license review.

## Demo

[![Meet Corebrum, the Physical AI Operating System](docs/images/demo.jpg)](https://www.youtube.com/watch?v=a010iQF9h7g)

[Meet Corebrum](https://www.youtube.com/watch?v=a010iQF9h7g) walks through the desktop with ROS 2, Gazebo, RealSense, and the built-in AI agents.

## Current status

Supported hosts are Ubuntu Server 24.04 and 26.04 on x86-64 and ARM64. On 2026-10-28 the install and the running system were confirmed on both releases. The desktop, ROS 2, RealSense, Corebrum Synapse, and the AI agents run on both, including a Raspberry Pi. Ubuntu 24.04 installs ROS 2 Jazzy. Ubuntu 26.04 installs ROS 2 Lyrical. Both lock with gtklock. See `docs/decisions/0089-noble-gtklock.md`. The phase record is in `COREBRUM_BUILD_PLAN.md`. Other Ubuntu releases are rejected before any package is installed. See `docs/decisions/0088-ubuntu-2404.md`.

## Corebrum Apps

[Browse Corebrum Apps](https://marketplace.corebrum.com/apps) for standalone
robotics tools. Developers can [publish an app](https://marketplace.corebrum.com/publish/app)
by submitting a public GitHub release. Valid releases publish immediately
after automated checks. See the [app developer guide](docs/development/corebrum-apps.md)
for packaging and testing.

## Install

[Ubuntu Server installation](docs/installation/ubuntu-server-install.md) walks through installing Ubuntu Server 24.04 or 26.04, opening SSH from a Mac, adding a GitHub key on the server, and cloning this repository. After that, return here for the Corebrum OS install.

Ubuntu Desktop and the NVIDIA Jetson image, including AGX Orin, Orin Nano, and Thor, start GNOME. Turn that session off before the Corebrum OS desktop install, then reboot:

```bash
sudo systemctl set-default multi-user.target
sudo reboot
```

Log in on the text console after the reboot. The installer records GNOME's greeter and starts the Corebrum login on the following boot. GNOME stays installed. The same steps, and how to boot the Ubuntu or NVIDIA desktop again, are in `docs/installation/desktop.md`. Ubuntu Server 24.04 and 26.04 on x86-64 and on other ARM machines keep their existing boot target. The same note is in `docs/installation/ubuntu-server-install.md` and `docs/installation/ubuntu-server.md`.

A fresh server does not have this repository yet:

```bash
sudo apt update
sudo apt install -y git ca-certificates
git clone https://github.com/Corebrum/corebrum-os.git
cd corebrum-os
sudo ./scripts/install.sh --profile desktop
```

`--profile desktop` installs the base profile first, then the Sway session and workstation services. You do not need to run `--profile base` before it.

After the `corebrum` command exists, the same install is `sudo corebrum install desktop`.

Reboot when that finishes. The login screen is on VT 7 (`Ctrl+Alt+F7`). VT 1 (`Ctrl+Alt+F1`) stays a text console. The steps are in `docs/installation/desktop.md`.

Add `--enable-ssh` on that same command if you want OpenSSH enabled during the install:

```bash
sudo ./scripts/install.sh --profile desktop --enable-ssh
```

The Cursor agent install, `agent login`, and a `PATH` line in `~/.bashrc` stay on your account. The installer does not write a home directory and does not install Cursor. The editor in the base profile is `nano`.

### Local AI models

Super+Space **AI Agents** installs Ollama. Claude Code, Codex, Hermes, OpenClaw, and Corebrum Synapse can then run on a model on this computer, with no cloud API key. See [Local AI models](docs/local-models.md).

### Updates

Super+Space **Updates** upgrades Ubuntu, this checkout, ROS 2, RealSense, Zenoh, Corebrum Synapse, and the AI agents already installed. **All** runs those seven steps in order. A login reminder once a week points at that menu and does not apply upgrades. The row-by-row commands are in `docs/installation/desktop.md` and `docs/decisions/0045-software-updates.md`.

### Jetson mapping and VIO

The reference Physical AI kit is **Jetson Orin or Thor** with native GPIO (JETGPIO), an L298N motor driver, and a **RealSense with IMU** (D435i, D455, or D456). GPIO drive and Cloud teleop are validated on Orin; **VIO mapping acceptance (D1/D2)** is recorded on hardware when complete.

On the robot, install optional ROS slices, then let Corebrum Synapse own bringup:

```bash
sudo corebrum install ros
sudo corebrum install ros --mapping   # Nav2 + RTAB-Map
sudo corebrum install ros --vio        # robot_localization (Isaac ROS is operator-installed)
```

```bash
synapse embodiment setup    # odomSource=vio on Jetson
synapse start vio           # Isaac cuVSLAM (see docs/installation/jetson-vio.md)
synapse up real --map
```

Cross-repo checklist: [docs/acceptance/jetson-vio-cross-repo.md](docs/acceptance/jetson-vio-cross-repo.md). Jetson wiring: [docs/installation/jetson-robot.md](docs/installation/jetson-robot.md).

### Headless server

The base profile is the Ubuntu Server foundation. It runs `apt-get update` and installs `curl`, `ca-certificates`, `tmux`, and `nano`. `--enable-ssh` installs OpenSSH and enables the `ssh` service. `hostname -I` prints an address you can connect to.

```bash
sudo ./scripts/install.sh --profile base --enable-ssh
hostname -I
```

## Preview the base install

On Ubuntu Server 24.04 or 26.04, x86-64 or ARM64:

```bash
./scripts/install.sh --profile base --dry-run
```

`--dry-run` prints the intended actions. It does not install packages, enable services, or write `/etc` or `/var`.

Apply it only on a machine you intend to turn into a Corebrum base system:

```bash
sudo ./scripts/install.sh --profile base
sudo ./scripts/validate/base.sh
```

OpenSSH is opt-in:

```bash
sudo ./scripts/install.sh --profile base --enable-ssh
```

## Preview the desktop install

```bash
./scripts/install.sh --profile desktop --dry-run
```

`--dry-run` prints the desktop actions. It does not install packages or write configuration. The install command is in [Install](#install) above.

## Checks

```bash
make check
```

`make check` runs ShellCheck, unit tests, and dry-runs of the base and desktop profiles. Development requirements are in `docs/development/requirements.md`.
