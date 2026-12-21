# 0146. Opt-in suspend to RAM

Date: 2026-12-09
Status: Accepted

## Context

Decision 0044 kept suspend out of the power menu so a machine with cameras, Zenoh, and agents stays up until it is powered off. Decision 0132 blanks the panel on idle for the same reason: suspend and hibernate often leave USB sensors dead after wake. Demo laptops, including a ThinkPad and an Intel MacBook, still need a way to sleep without making that the robot default.

Ubuntu's logind suspends when a laptop lid closes. Corebrum had not set a lid policy, so a demo machine could sleep on lid close while the menu had no Sleep row. Raspberry Pi 5 suspend-to-RAM is a Raspberry Pi OS preview. It needs that OS, a bootloader rewrite, and beta packages. Corebrum stays on Ubuntu Server 24.04 and 26.04 and does not flash a bootloader for it. `systemctl suspend` on a laptop uses the Ubuntu kernel's existing suspend path.

## Decision

- Setup → Sleep is Off until this account turns it on. The choice is stored at `${XDG_STATE_HOME:-~/.local/state}/corebrum/sleep-mode`.
- Off keeps the session awake. Super+Shift+S explains that Sleep is off and does not suspend. System does not list Sleep.
- On lists Sleep above Log out when logind reports `CanSuspend` as `yes` or `challenge`. The row asks again. Cancel leaves the session running. The confirm says USB cameras often need a restart after wake.
- Super+Shift+S, once Sleep is on, locks with gtklock and then runs `systemctl suspend`. It does not ask again. Super+Escape stays lock only. If the screen cannot lock, sleep does not start.
- The session holds a logind delay inhibitor and locks before any suspend, including lid close, so resume shows the lock screen. The watcher listens with `gdbus monitor`. `busctl wait` arrived in systemd 257, and Ubuntu 24.04 ships systemd 255, so that verb is missing and a wait loop would spin. `busctl monitor` asks for BecomeMonitor, which the desktop session is denied, so that listener exits immediately and the lid can suspend with the screen still unlocked. A failed listener sleeps 5 seconds before the next inhibitor. swayidle's before-sleep runs the same lock and returns only after gtklock is up, which releases that delay inhibitor. See `docs/decisions/0148-sleep-watcher-gdbus.md`.
- Lid close follows the switch. The desktop install writes `/etc/systemd/logind.conf.d/50-corebrum-sleep.conf` with `HandleLidSwitch=ignore` and `HandleLidSwitchExternalPower=ignore`. Turning Sleep on rewrites both to `suspend` and restarts `systemd-logind`. A docked lid stays `ignore`. A later desktop install leaves a drop-in that already suspends. Uninstall removes the drop-in.
- There is no hibernate row and no idle suspend. Autodim remains the idle battery saver.
- A T2 MacBook's internal keyboard and trackpad sit on the `apple-bce` bridge. Parallel resume resets those USB devices before the bridge is restored. The kernel reports that the firmware changed, the disconnect fails, and the keyboard is gone while the lock screen is up. Unbinding the bridge before sleep does not bring it back. The desktop install puts `/usr/lib/systemd/system-sleep/corebrum-apple-bce` in place. Before suspend, on a machine where that driver is loaded, the hook sets `/sys/power/pm_async` to `0` and clears USB persist on the bridge's devices, so the bridge resumes before the keyboard is enumerated again. The hook appends to `/var/log/corebrum/apple-bce-sleep.log` and syncs that record. Machines without the driver skip the hook.

## Consequences

A desktop install that already ran needs `sudo ./scripts/corebrum.sh install desktop` again so the script, the shortcut, and the lid drop-in land. The drop-in applies on the next boot. Turning Sleep on or off applies the lid choice immediately. Robots stay awake until someone turns Sleep on. A RealSense or other USB camera may need its node started again after wake. Pi 5 suspend-to-RAM still waits on Ubuntu shipping that firmware and kernel.
