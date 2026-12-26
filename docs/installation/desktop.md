# Sway desktop

Phase 2 adds a keyboard-driven Wayland session on top of the base profile: Sway, Waybar, Kitty, Fuzzel, an app grid, Thunar, Firefox, GNOME Text Editor, Mako, and a greetd login. A new window splits the longer side of the focused tile: beside a wide tile, and below a tall tile. See `docs/decisions/0080-sway-session.md`.

The greeter is a minimal Sway. `corebrum-login` fills the screen with a transparent layer and draws `/usr/share/corebrum/logo.png` above a centered username and password card, with `/usr/share/hypr/wall2.png` behind it. There is no Login title. That picture glitches for a moment at each minute of the system clock. The username and password fields stay still. If that client cannot start, the greeter falls back to `wlgreet` and the separate logo. Super+Escape locks the screen on the same wallpaper. Both releases use gtklock 4: the logo, a centered password field, and Unlock, with the time and date in the top right. That picture glitches for a moment at each minute of the system clock. The password field stays still. Ubuntu 24.04 builds that gtklock because the archive package cannot lock Sway. See `docs/decisions/0089-noble-gtklock.md`, `docs/decisions/0097-lock-glitch.md`, `docs/decisions/0098-login-glitch.md`, `docs/decisions/0100-clock-glitch.md`, and `docs/decisions/0101-minute-glitch.md`. Quickshell is not in Ubuntu 26.04, so the bar and launcher are Waybar and Fuzzel, and the app grid is `corebrum-grid`. The earlier login and lock choices are `docs/decisions/0015-hyprlock-gtkgreet.md` and `docs/decisions/0037-login-lock-logo.md`. See `docs/decisions/0082-gtklock-password.md`, `docs/decisions/0083-login-lock-logo.md`, and `docs/decisions/0087-centered-login-lock.md`.

## Sway source

Sway, swaybg, swayidle, and wlgreet come from the Ubuntu archive on 24.04 and 26.04. Ubuntu 26.04 also installs gtklock. Ubuntu 24.04 builds gtklock 4.0.0. This branch does not add the Hyprland PPA. Preflight accepts Ubuntu Server 24.04 and 26.04 on x86-64 and ARM64. Waybar, Fuzzel, and PipeWire stay on the Ubuntu archive. The package difference from the Hyprland desktop on `master`, including the Ubuntu 24.04 versions, is `docs/installation/sway-hyprland.md`. See `docs/decisions/0080-sway-session.md`, `docs/decisions/0088-ubuntu-2404.md`, and `docs/decisions/0010-ubuntu-2604-packages.md`.

A Raspberry Pi 5 keeps two DRM devices: `v3d` on card0 has no HDMI connector, and `vc4` carries the display. The greeter, the session, and the lock screen select that vc4 device when it is present and leave an x86-64 machine unchanged. See `docs/decisions/0060-arm64-desktop.md`.

Super+Space is a GTK window on the overlay layer so it stays visible over fullscreen windows: the idle list keeps parent menus such as AI Agents and ROS, and typing `grok` or `gazebo` adds that submenu item. Fuzzel still opens the submenus with the same layer when GTK cannot start. The desktop packages are `python3-gi`, `gir1.2-gtk-3.0`, and `libgtk-layer-shell0`. The window requests Gdk 3. The NVIDIA Jetson image also ships Gdk 4, and an unversioned import loads that one. GTK 3 then does not start, Super+Space falls back to Fuzzel, and Fuzzel does not search the hidden submenu files. See `docs/decisions/0030-menu-search-submenus.md`, `docs/decisions/0093-gdk3-menu-search.md`, and `docs/decisions/0127-super-space-overlay-layer.md`.

The same profile installs Ubuntu `espeak-ng-espeak`. That package depends on `espeak-ng` and provides the `espeak` command. Noble publishes 1.51+dfsg-12build1 and resolute publishes 1.52.0+dfsg-5build1. `corebrum speak` uses that command. Speech recognition is not part of this install. `corebrum voice hear --install` adds Ubuntu `pocketsphinx` when the operator asks for it. See `docs/decisions/0031-espeak-ng.md`, `docs/decisions/0052-local-speech.md`, and `docs/decisions/0054-local-speech-recognition.md`.

The same profile installs Ubuntu `gnome-text-editor`. Noble publishes 46.3-0ubuntu2 and resolute publishes 50.1-0ubuntu0.1. Super+Space lists that application as Text Editor. Typing `notepad` finds the same row. See `docs/decisions/0039-text-editor.md`.

The same profile installs Ubuntu GStreamer so `synapse desktop` can send the screen to Corebrum Cloud: `gstreamer1.0-tools`, `gstreamer1.0-plugins-base`, `gstreamer1.0-plugins-good`, `gstreamer1.0-plugins-ugly`, and `gstreamer1.0-pipewire`. The ugly plugins package supplies `x264enc`. PipeWire, WirePlumber, and `xdg-desktop-portal` are already part of this install. Screen capture stays on `xdg-desktop-portal-wlr`. See `docs/decisions/0036-gstreamer-desktop.md`.

Preview the plan without changing the system:

```bash
./scripts/install.sh --profile desktop --dry-run
```

The dry-run prints the PPA, the pin, and the package list. It exits 0.

Apply it with:

```bash
sudo ./scripts/install.sh --profile desktop
```

The same install from the checkout is `sudo ./scripts/corebrum.sh install desktop`. After the command is linked, that is `sudo corebrum install desktop`. See `docs/installation/cli.md`.

That command also installs the base profile if it is not already present. It needs 12 GiB free on `/`. It enables `greetd` and sets the default target to `graphical.target` when that is not already the default. When `/etc/systemd/system/display-manager.service` is a symlink to another greeter, such as GDM on Ubuntu Desktop or on an NVIDIA Jetson, the install records that target in `/etc/corebrum/desktop.state` and removes the symlink so greetd can take the alias. It also records `/etc/X11/default-display-manager` and writes `/usr/sbin/greetd` there, so a later `gdm3` package upgrade keeps the Corebrum greeter. The running greeter stays up. greetd starts on the next boot. A machine with no other greeter, including Ubuntu Server, keeps the greetd enable sequence. Sway comes from the Ubuntu archive. This command does not add a PPA. See `docs/decisions/0090-display-manager.md`, `docs/decisions/0096-ubuntu-desktop.md`, and `docs/decisions/0144-gdm-upgrade-greeter.md`.

The same command copies `wall0.png` through `wall3.png` from `config/hypr/wallpapers` to `/usr/share/hypr`. Login and lock use `wall2.png`. A package upgrade cannot put the upstream images back, because those paths are diverted. See `docs/decisions/0024-corebrum-wallpapers.md`. The same install copies `config/brand/logo.png` to `/usr/share/corebrum/logo.png`. Login and lock draw that file above the prompt. See `docs/decisions/0037-login-lock-logo.md` and `docs/decisions/0083-login-lock-logo.md`.

## After a successful install

Reboot. The greeter is on VT 7 (`Ctrl+Alt+F7`). Log in with an existing user. Sway starts from `/usr/local/bin/corebrum-session` using `/etc/corebrum/sway/config`. The first login opens a setup wizard: ROS 2, then RealSense, then Corebrum Synapse, then the AI agents. RealSense and Corebrum Synapse stay closed until ROS 2 is installed, because RealSense stops when the ROS apt source is missing. Each step accepts Install, Skip, or Exit. When ROS 2, RealSense, Corebrum Synapse, and every AI agent are already installed, login writes `${XDG_STATE_HOME:-~/.local/state}/corebrum/setup-done` and does not open the wizard. Exit and a finished wizard write that same marker, and later logins do not open the wizard. `corebrum-setup again` opens it after that. Super+Space can still install each piece on its own. See `docs/decisions/0042-setup-wizard.md`. Super+Space lists Updates. Choosing Ubuntu runs `apt-get update` and `apt-get upgrade` on the current release. Corebrum fast-forwards this checkout and runs `sudo corebrum install desktop`. ROS 2 reruns `sudo corebrum install ros` and upgrades the `ros-<distro>-*` packages already installed, including the Zenoh router package. RealSense reruns `sudo /usr/local/lib/corebrum/realsense-install.sh` at the pins in that script when librealsense is already installed. Zenoh reinstalls the pinned client in `/opt/corebrum/zenoh-cli` and the pinned fleet package. Corebrum Synapse restores `.mcp.json`, fast-forwards its checkout, rebuilds it, and runs `synapse init --yes`. MCP setup rewrites that tracked file with this machine's ROS wrapper. AI Agents reruns the install command only for CLIs already on `PATH`. All runs those seven steps in order and stops on the first failure. The terminal says when `/var/run/reboot-required` exists and does not reboot. A login reminder once a week asks the operator to open Updates and does not apply upgrades. See `docs/decisions/0045-software-updates.md`. The session runs `sway --config /etc/corebrum/sway/config`. See `docs/decisions/0080-sway-session.md`. When `/proc/modules` lists the proprietary NVIDIA driver, the greeter and the session add `--unsupported-gpu` and set `WLR_NO_HARDWARE_CURSORS=1`. The same install adds `_greetd` to the `video` and `render` groups. See `docs/decisions/0091-sway-nvidia.md`.

| Key | Action |
| --- | --- |
| Super+Return | Kitty |
| Super+K | Clear the terminal screen |
| Super+Shift+Return | Firefox |
| Super+Shift+F | Files |
| Super+Shift+N | Text Editor |
| Super+W | Close the focused window |
| Super+Q | Close the focused window |
| Super+F | Fullscreen |
| Super+T | Float or tile |
| Super+C | Copy |
| Super+X | Cut |
| Super+V | Paste |
| Super+Space | Fuzzel launcher. ROS 2 is listed there as `ROS 2   install` until `corebrum install ros` has been run, then as `ROS`. `Zenoh network` appears beside it only after that install |
| Super+Alt+Space | App grid |
| Super+S | Floating Kitty terminal |
| Super+A | Default AI agent in a floating terminal (set under AI Agents when the CLI is installed) |
| Super+1 … Super+5 | Switch every screen to that workspace |
| Super+Shift+1 … Super+Shift+5 | Move the window to that workspace on the same screen |
| Super+Arrows | Move focus to the tile in that direction on the screen |
| Super+Shift+Arrows | Swap with the tile in that direction on the screen |
| Super+Escape | Lock the screen with gtklock. Type the account password and press Enter, or press Unlock |
| Super+Shift+Escape | Pause autolock, or resume it |
| Super+Shift+S | Sleep. Locks, then suspends, when Setup → Sleep is On |
| Super+Shift+E | Log out and return to the greeter |
| Control+Space | Transcribe the microphone. Press again to copy the words |
| Print | Copy a selected area |
| Super+P | Copy a selected area |
| Super+Shift+P | Copy the whole screen |
| Super+Print | Record a selected area to `~/Videos` |
| Super+Shift+Print | Stop the recording |
| Super+Alt+P | Record a selected area to `~/Videos` |
| Super+Alt+Shift+P | Stop the recording |
| Super+Shift+C | Clipboard history |
| Ctrl+Alt+F1 | Text console |

Super+W and Super+Q both close the focused window. See `docs/decisions/0104-close-window-keys.md`. Super+C copies, Super+X cuts, and Super+V pastes in the focused window. A terminal receives Ctrl+Shift instead of Ctrl, so Ctrl+C there still interrupts the program. Clipboard history is Super+Shift+C, and Super+T floats or tiles the window. See `docs/decisions/0028-copy-paste-keys.md` and `docs/decisions/0086-sway-edit-keys.md`.

Super+K clears the focused Kitty window to the prompt and erases its scrollback. That is Kitty's Command+K action. Another window ignores the key. A Kitty window that is already open picks up the shortcut the next time it starts. Super+Arrows move focus to the tile in that direction on the screen. Super+Shift+Arrows swap with that tile. See `docs/decisions/0053-terminal-clear.md` and `docs/decisions/0085-spatial-tile-keys.md`.

A link clicked in the terminal opens on the current workspace. Firefox or Chromium already on that workspace gets a new tab. When neither window is on that workspace, a new window opens there, including when a browser is open on another workspace. One browser already running is the one that opens. When both are running on other workspaces, or neither is running, the desktop default for https is used. A terminal that is already open keeps the previous opener until it starts again. `sudo corebrum install desktop` copies the helper and the Kitty config. Super+Space Updates on the Corebrum row fast-forwards this checkout and runs that same install. See `docs/decisions/0147-terminal-link-workspace.md`.

Control+Space transcribes the chosen microphone. The first press listens for up to 60 seconds. The next press stops, copies the words, and shows them. If transcription is not installed, Control+Space asks Yes or No. Yes installs Ubuntu `pocketsphinx` in a terminal. Super+Space Setup then Voice tests speak, picks a microphone, hears once, or installs recognition. `corebrum voice hear 8` still records for a fixed time in a terminal. See `docs/decisions/0055-transcribe-key.md`, `docs/decisions/0071-transcribe-control-space.md`, and `docs/decisions/0122-voice-menu-mic.md`.

`corebrum install desktop` installs the recorder and the camera preview as executable files. Running that install again marks an older copy executable when its contents are already current. Super+Print and Super+Alt+P record the selected area to `~/Videos`. The list offers Screen, Screen and audio when a microphone is present, Screen and webcam when a camera other than RealSense is present, and Screen and RealSense when `pyrealsense2` is installed. Audio and camera can be chosen together. Audio uses the default microphone. Webcam and RealSense video sit in the bottom-right of the selection. Sway moves that window into the corner before the recording starts, so the picture is inside the selected area. Choosing RealSense uses that camera, so a demo that needs it should choose Screen, audio, or the webcam. With none of those devices, the shortcut records the screen immediately. See `docs/decisions/0040-record-camera.md` and `docs/decisions/0102-sway-record-preview.md`.

Super+Space includes Keybindings. That entry lists the Super shortcuts in the table above. Choosing a row closes the list and does not run the shortcut.

Super+Space Setup lists Autolock. The screen locks after 10 minutes idle unless that menu, or Super+Shift+Escape, turns on Stay awake. The other rows are 5 minutes, 30 minutes, and 1 hour. The current row is marked on. Choosing a time leaves Stay awake on and closes the list. Escape closes it without a change. Stay awake lasts until it is turned off or the session ends. See `docs/decisions/0022-autolock.md`, `docs/decisions/0080-sway-session.md`, and `docs/decisions/0105-autolock-close.md`.

Super+Space Setup lists Autodim. The default is Off. The other rows are 5 minutes, 10 minutes, 30 minutes, and 1 hour. The current row is marked on. Autodim is independent of Autolock; Stay awake pauses both. Any input turns the display back on. See `docs/decisions/0132-autodim-display-battery-wake.md`.

Super+Space Setup lists Sleep after Autodim. The default is Off. On stores the choice for this account. Super+Shift+S then locks with gtklock and runs `systemctl suspend`. System lists Sleep above Log out when the machine can suspend, asks again, and Cancel leaves the session running. Closing the lid follows the same switch: Off ignores the lid, and On locks the screen and then suspends. The installed lid policy takes effect on the next boot, and turning Sleep on or off applies it immediately. A docked lid stays awake. On a T2 MacBook, suspend resumes the keyboard's bridge before the keyboard itself, so the keyboard and trackpad can wake. USB cameras often need a restart after wake. There is no hibernate row and no idle suspend. See `docs/decisions/0146-opt-in-sleep.md`.

Super+Space System lists About, Log out, Reboot, and Power off. Sleep appears above Log out only after Setup → Sleep is On. About opens a floating Kitty window with processor, graphics, memory, storage, Corebrum and Synapse versions, Ubuntu, uptime, and the last apt upgrade. `corebrum about` prints the same card. Sleep, Log out, Reboot, and Power off each ask again, and Cancel leaves the session running. Log out is the same exit as Super+Shift+E: Sway exits and the greeter returns. Reboot runs `systemctl reboot`. Power off runs `systemctl poweroff`. Typing about, reboot, shutdown, log out, or sleep finds that row. See `docs/decisions/0110-about-menu.md`, `docs/decisions/0044-power-menu.md`, `docs/decisions/0099-power-menu-sway.md`, `docs/decisions/0146-opt-in-sleep.md`, and `docs/decisions/0148-sleep-watcher-gdbus.md`.

Waybar is the top bar: workspaces 1 through 5 at the left, then the window title, CPU, memory, volume, battery, Cloud, tray, and clock. The session starts `/usr/local/bin/corebrum-waybar`, which uses `~/.config/waybar/config.json` or `style.css` when those files exist and otherwise uses `/etc/corebrum/waybar/`. See `docs/decisions/0151-waybar-user-override.md`. The Cloud chip reads local Synapse process state every 30 seconds and does not start `synapse status`. See `docs/decisions/0150-cloud-widget-local-status.md`. Empty workspaces stay listed. The workspace showing on each screen is teal. Each bar shows workspaces 1 through 5 for that screen. When an external monitor is connected, Super+1 through Super+5 switch both screens together. See `docs/decisions/0152-paired-workspaces.md`. On desktops without a battery, Waybar hides the battery segment. See `docs/decisions/0124-waybar-battery.md` and `docs/decisions/0126-waybar-wifi-tray-only.md`. Wi-Fi uses the Blueman tray icon only (no second Wi-Fi icon on the bar). When a battery is present and the pack discharges to about 10%, `corebrum-battery-notify` turns the display on if it was dimmed, then sends one critical Mako popup until charge rises above that level or the machine is no longer discharging; see `docs/decisions/0128-battery-low-notification.md` and `docs/decisions/0132-autodim-display-battery-wake.md`. Volume, mute, microphone mute, and brightness keys change the level and show a notification at the top right. On a MacBook with a Touch Bar, those brightness keys adjust the main display; Shift+brightness or the keyboard-brightness keys adjust the Touch Bar strip. See `docs/decisions/0135-mac-display-backlight.md`. The services profile installs `brightness-udev` so the `video` group can write the panel backlight. After the first desktop install, log out once so that group applies to your session. A Sway reload alone does not refresh group membership. Other applications use the same Mako popups. A transparent bar on the wallpaper reads `Corebrum: The Physical AI Operating System`. The grid starts with Terminal, Files, and Browser. Add a robotics tool later by appending `Label|command` to `/etc/corebrum/dashboard/tiles.conf`. Do not put `|` or `#` in the command.

```bash
./scripts/validate/desktop.sh
```

That script checks packages, config files, that greetd is enabled, and that `sway -C` accepts `/etc/corebrum/sway/config`. It does not prove the session tiled a window. After you log in, confirm Super+Return, two windows tiling, Super+1 and Super+2, Super+F, and that Waybar shows the clock. Then switch to VT 1 and back.

Firefox is Ubuntu's transitional package. That package installs the Firefox snap while it is being unpacked, and only when snapd is already running. The NVIDIA Jetson image ships the package without the snap, and installing that same package again does not unpack it. The desktop profile runs `snap install firefox` when `/snap/bin/firefox` is missing. A later desktop install leaves an existing Firefox snap in place. Super+Space shows that Firefox row with the Firefox logo. See `docs/decisions/0092-firefox-snap.md`.

Firefox opens the Getting Started pages at `http://127.0.0.1:8765/getting-started/`. Super+Space lists Getting Started with the Corebrum icon at `/usr/share/corebrum/icon.png` and opens that same page in Firefox. Login and lock keep `/usr/share/corebrum/logo.png`. See `docs/decisions/0094-getting-started-icon.md`. Typing docs, help, or guide finds the row. See `docs/decisions/0078-getting-started-menu.md`. A Node.js server on `127.0.0.1` port 8765 serves those pages from `/usr/share/corebrum/getting-started/`. Foxglove also defaults to 8765, so a machine that runs both should point Foxglove at another port. `COREBRUM_GETTING_STARTED_PORT` can change the server port, and Firefox, Super+Space, and desktop validation still open 8765 unless those are changed with it. See `docs/decisions/0143-loopback-port-8765.md`. It uses the desktop Node.js 26 binary and does not install another package. The homepage is unlocked, so Firefox settings can point somewhere else. Super+Shift+Return still runs `firefox` with no address, and that saved homepage is what opens. See `docs/decisions/0077-getting-started-homepage.md`. The pages cover the desktop, ROS 2, Zenoh, RealSense, Corebrum Synapse, the AI agents, keybindings, and the `corebrum` and `synapse` commands. The welcome page lists the agent marks from corebrum.com under the tool marks. Ollama stays in the tool row. When one of those changes, update the matching file under `config/getting-started/` and, for a new section, `config/getting-started/nav.html`.

Super+Space lists Text Editor from the `gnome-text-editor` package installed with this profile. Choosing it opens a window for a new document. Typing `notepad` finds that row. Super+Shift+N opens it directly. See `docs/decisions/0039-text-editor.md`.

Super+Space lists Chromium separately. The entry says `install` until Canonical's `chromium` snap is present, and choosing it installs that snap. Ubuntu does not publish a Chrome or Chromium deb; `chromium-browser` is the transitional package, and the browser itself is the snap. After it is installed, the same entry launches `/snap/bin/chromium` and shows the Chromium logo. The snap's own `Chromium Web Browser` desktop files stay out of this menu.

The desktop draws `/usr/share/hypr/wall2.png` on every output. Super+Space lists Wallpaper. Choosing it lists the Corebrum wallpapers in `/usr/share/hypr` and images in `~/Pictures` and `~/Pictures/Wallpapers`. Add image opens a file chooser, copies a PNG, JPEG, or WebP into `~/Pictures/Wallpapers`, and sets that copy. The chosen image is saved under the user's state directory and drawn by `swaybg` on later logins, over that default. Login and lock stay on `/usr/share/hypr/wall2.png`. The desktop profile installs Ubuntu `swaybg`. See `docs/decisions/0043-hyprpaper-desktop.md`, `docs/decisions/0075-wallpaper-add-image.md`, and `docs/decisions/0080-sway-session.md`.

Super+Space lists Remote desktop. The entry says `install` until `wayvnc` is installed. Choosing it installs the Ubuntu package when this archive has one. Ubuntu 26.04 publishes `wayvnc` 0.9.1. After that, Start shares the logged-in desktop on port 5900 and opens the connection steps, including the password. A Mac uses Finder's Connect to Server with the `vnc://` address. Screen Sharing can use the same address without that prefix. It asks for the password and does not ask for a name. The picture uses the 24-bit color Screen Sharing can draw, so the Mac window shows the desktop. The Command key acts as Super, and Command+V pastes inside the shared desktop. Screen Sharing leaves its clipboard commands gray on this connection, so text copied in another Mac app is not sent. Windows uses TigerVNC Viewer with the address and `::5900`. One colon is a display number in TigerVNC, so the address is typed with both colons. The Remote Desktop app on Windows does not open this session. Linux uses Remmina with protocol VNC, the address and `:5900`, and an empty username. TigerVNC on Linux uses the Windows addresses. Those viewers keep Alt as Alt. Stop ends it. The server does not start at login, and the desktop profile does not install `wayvnc`. See `docs/decisions/0027-vnc-menu.md`.

Super+Space lists Wormhole. The entry says `install` until the `wormhole` command is present. Choosing it installs Ubuntu `magic-wormhole` when this archive has a candidate. Ubuntu 24.04 publishes 0.12.0-1.1 and Ubuntu 26.04 publishes 0.18.0-1build1. Both are architecture-independent packages, so an arm64 machine and an amd64 machine install the same package for that release. After that, Send asks for a file or folder path and runs `wormhole send`. The terminal prints a short code and stays open until Enter. Receive on the other machine asks for that code and runs `wormhole receive`. The file is saved in `~/Downloads` when that directory exists, and otherwise in the home directory. Wormhole still asks before it writes the file. The machines exchange the code through Wormhole's mailbox, which can use the public relay. The file bytes go directly when the two machines can see each other. The desktop profile does not install the package. See `docs/decisions/0106-wormhole-transfer.md`.

Super+Space also lists AI Agents. The row icon is the AI Agents mark at `/usr/share/corebrum/agents.png`. See `docs/decisions/0070-agents-menu-icon.md`. Each CLI says `install` until its command is present. Choosing it installs that CLI, or launches it in a terminal when it is already installed. Typing the CLI name, such as `grok`, at the Super+Space prompt finds that CLI. The idle menu still shows AI Agents, and that submenu still lists the CLIs. The list is Antigravity CLI, Claude Code CLI, Codex CLI, Cursor CLI, Grok CLI, Hermes CLI, and OpenClaw. Gemini CLI is not listed: since June 18, 2026 it no longer signs in Gemini Code Assist for individuals, and Antigravity CLI is the replacement. The desktop profile does not install them. Grok's npm install runs as root and then returns `~/.grok` to the logged-in account, so the CLI can save its sign-in. See `docs/decisions/0016-agent-menu.md` and `docs/decisions/0103-grok-home-owner.md`.

Super+Space AI Agents lists Ollama with the publisher CLIs. The row icon is the Ollama mark at `/usr/share/corebrum/ollama.png`. See `docs/decisions/0065-ollama-menu-icon.md`. The entry says `install` until the `ollama` command is present. Choosing it installs Ubuntu `zstd` when that command is missing, then runs the official installer from `https://ollama.com/install.sh`. After that, the same entry lists local models and runs the chosen one with `ollama run`. The desktop profile does not install Ollama. See `docs/decisions/0032-ollama-menu.md`. Pointing the AI agents and Corebrum Synapse at a local model is in `docs/local-models.md`.

Super+Space lists Zenoh fleet. Zenoh fleet and Zenoh network use the Zenoh mark at `/usr/share/corebrum/zenoh.png`. See `docs/decisions/0068-zenoh-menu-icon.md`. The entry says `install` until `zenoh-fleet` is present. Choosing it installs `@corebrum/zenoh-fleet` 0.1.8 with the desktop Node.js, then runs the wizard in the home directory. The default files land in `~/local-fleet/`. The menu applies that directory: a hub keeps `corebrum-zenoh-router.service`, and a member connects to it. The desktop profile does not install the package. See `docs/decisions/0033-zenoh-fleet-menu.md`.

Super+Space lists Corebrum Synapse after ROS 2 is installed. The row icon is the Corebrum Synapse mark at `/usr/share/corebrum/icon.png`. See `docs/decisions/0064-synapse-menu-icon.md`. The entry says `install` until `synapse init` has written `~/.synapse/config.json`. Choosing it installs `build-essential` and `python3` when they are missing. It uses the Corebrum Synapse checkout next to this one, and clones `https://github.com/Corebrum/corebrum-synapse.git` when that directory is missing. When the directory beside the checkout is not writable, the clone is `~/synapse`. See `docs/decisions/0073-synapse-clone-home.md`. It then compiles `rclnodejs` against the installed ROS distro, regenerates its messages for that distro, installs the `node-datachannel` prebuild that `synapse connect` needs for ARC, and runs `synapse init --yes`, which puts the CLI on the Zenoh RMW and registers every agent already installed. Installing an agent later writes that same registration into the agent. The top bar shows Corebrum Synapse status and can connect or disconnect Corebrum Cloud. The desktop profile does not install Corebrum Synapse. After it is installed, typing an action such as `Motors: Start` at the Super+Space prompt runs that action. The idle menu still shows Corebrum Synapse. See `docs/decisions/0026-synapse-menu.md`, `docs/decisions/0030-menu-search-submenus.md`, and `docs/decisions/0041-synapse-clone.md`.

Super+Space lists Corebrum Cloud. The row icon is the Corebrum Synapse mark at `/usr/share/corebrum/icon.png`. Choosing it opens Cloud actions: Set up Cloud (login, register, connect), Sign in, Register, Connect, Disconnect, Account status, and Open website. Open website runs `firefox https://cloud.corebrum.com`. The row does not install a browser. Waybar Cloud opens the same choices in Fuzzel with a local status line. See `docs/decisions/0076-synapse-cloud-menu.md`, `docs/decisions/0079-synapse-cloud-firefox.md`, and `docs/decisions/0118-cloud-connect-wizard.md`.

Super+Space lists Corebrum Skills after Corebrum Synapse is installed. The launcher sorts the idle list by name. Corebrum Cloud follows Corebrum Synapse, and Corebrum Skills follows that row. Ubuntu's `nm-connection-editor` row is listed as Network Configuration, so it sorts with the other N entries. The row icon is the Corebrum Synapse mark at `/usr/share/corebrum/icon.png`. See `docs/decisions/0067-skills-menu-icon.md` and `docs/decisions/0074-corebrum-skills-name.md`. The idle menu stays one row. Choosing it lists, searches, installs, or removes a skill in a terminal through `synapse skills`. Refresh does not install a skill. An agent that wants a skill waits for `corebrum-skills-approve`. Yes continues. Anything else cancels. The helper does not run npm or git. The desktop profile does not preinstall skills. Search picks a marketplace match and installs its owner/skill ref. List and Remove pick a registered skill to uninstall. After a successful install, the terminal reminds you to restart AI agents and can open AI Agents or ROS when the skill looks stack-dependent. See `docs/decisions/0047-synapse-skills.md`, `docs/decisions/0119-skills-restart-deps.md`, and `docs/decisions/0120-skills-search-install.md`.

## Node.js

The desktop profile installs Node.js 26.x, the npm that ships with that build, and pnpm. nvm `v0.40.8` lives at `/usr/local/nvm`. Ubuntu 26.04 publishes Node.js 22, so this does not come from apt and it does not add a repository. The decision is `docs/decisions/0012-node-nvm.md`.

A Corebrum terminal is a login shell, so `node`, `npm`, `pnpm`, and `nvm` are on `PATH`. The installer does not write `~/.nvm` or `~/.bashrc`. A terminal that was already open before the install picks them up the next time it starts. Installing another Node version with `nvm install` needs root, because the checkout is root-owned. A second desktop install leaves an existing Node 26.x and an existing pnpm in place.

## Recovery

From the text console on VT 1:

```bash
sudo systemctl disable greetd.service
sudo systemctl set-default multi-user.target
sudo reboot
```

A broken Sway config sends you back to the greeter, because greetd starts it again when the session exits. That greeter is `corebrum-login` inside a minimal Sway, `wlgreet` if that client cannot start, and agreety when neither is installed. Edit `/etc/corebrum/sway/config` from VT 1. The previous greetd config, if the installer replaced one, is under `/var/log/corebrum/backups/`.

## Ubuntu Desktop and the NVIDIA Jetson desktop

Ubuntu Desktop and the NVIDIA Jetson image (AGX Orin, Orin Nano, Thor, and the other Jetson boards) start GNOME through GDM. Corebrum can be installed on that same machine. GNOME stays installed. One greeter owns the display after each boot.

Before the Corebrum desktop install, boot to a text console so GNOME releases the display:

```bash
sudo systemctl set-default multi-user.target
sudo reboot
```

Log in on the text console after the reboot. `Ctrl+Alt+F1` is that console when a greeter is still up. Then install the desktop profile from this checkout and reboot:

```bash
sudo ./scripts/install.sh --profile desktop
sudo reboot
```

The same install is `sudo corebrum install desktop` after the `corebrum` command exists. The installer writes the previous greeter in `/etc/corebrum/desktop.state` as `previous_display_manager`, writes the previous `/etc/X11/default-display-manager` value as `previous_default_display_manager`, and points that file at `/usr/sbin/greetd`. The next boot starts Corebrum. A later `gdm3` upgrade reads that file and refreshes the same greetd alias. Ubuntu Server has no GNOME greeter, so that machine skips the `multi-user.target` step.

### Switch to the Ubuntu or NVIDIA desktop

Corebrum stays installed. The next boot opens GNOME. Run this from the text console or from a Corebrum terminal:

```bash
previous="$(grep '^previous_display_manager=' /etc/corebrum/desktop.state | tail -n 1 | cut -d= -f2-)"
selector="$(grep '^previous_default_display_manager=' /etc/corebrum/desktop.state | tail -n 1 | cut -d= -f2-)"
if [[ -z "$previous" ]]; then
  printf '%s\n' "No previous greeter is recorded in /etc/corebrum/desktop.state"
  exit 1
fi
sudo systemctl disable greetd.service
sudo ln -sfn -- "$previous" /etc/systemd/system/display-manager.service
if [[ -n "$selector" ]]; then
  printf '%s\n' "$selector" | sudo tee /etc/X11/default-display-manager >/dev/null
fi
sudo systemctl set-default graphical.target
sudo reboot
```

`previous_display_manager` is present when this machine had another greeter at install time. `previous_default_display_manager` is the selector that greeter's package upgrades rewrite. Leave `/etc/corebrum/desktop.state` in place so the switch back to Corebrum can read that same path.

### Switch to Corebrum

```bash
sudo rm -f /etc/systemd/system/display-manager.service
sudo systemctl enable greetd.service
printf '%s\n' /usr/sbin/greetd | sudo tee /etc/X11/default-display-manager >/dev/null
sudo systemctl set-default graphical.target
sudo reboot
```

The Corebrum login is on VT 7. A later `sudo corebrum install desktop`, including Super+Space Updates on the Corebrum row, selects this login again for the next boot.

### Return to the previous desktop

```bash
sudo corebrum uninstall desktop
sudo systemctl set-default graphical.target
sudo reboot
```

Uninstall disables greetd, puts the recorded greeter back, and restores the boot target recorded at install time. That target is the text console from the prepare step, so the `graphical.target` command is what opens GNOME. Sway, Firefox, GNOME, and the other Ubuntu packages stay installed. Run uninstall first, then set the graphical target. See `docs/decisions/0096-ubuntu-desktop.md`.

## Removal

```bash
sudo ./scripts/uninstall.sh --profile desktop
```

This disables greetd, restores the previous default target when this installer changed it, restores the previous greetd config from the backup it recorded, puts back the recorded `display-manager.service` symlink when one was recorded, restores `/etc/X11/default-display-manager` from the recorded value, and deletes Corebrum files under `/etc/corebrum` and `/usr/local/bin`. It also removes a Hyprland PPA source, pin, and key left by an earlier install. When `/usr/local/nvm/.corebrum-managed` is present it also removes that nvm checkout and the Node.js block in `/etc/bash.bashrc`. Sway, Hyprland, Waybar, Firefox, GNOME, and the other Ubuntu packages stay installed. On a machine that prepared for Corebrum by selecting the text console, follow [Return to the previous desktop](#return-to-the-previous-desktop) so GNOME starts. Reboot afterward.

`./scripts/uninstall.sh --profile base` still refuses to remove the base packages.

## What is not done

The operator continued to Phase 3 after an earlier Hyprland session showed Waybar. This branch starts Sway after `corebrum install desktop`. Confirm the key table above on that session. Workstation services are documented in `docs/installation/services.md`. Quickshell, ROS 2, Zenoh, RViz, Gazebo, and RealSense are not part of this install. Corebrum Synapse is not installed by the desktop profile. Super+Space offers it after `corebrum install ros`.
