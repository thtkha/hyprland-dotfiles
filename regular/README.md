# Hyprland with Quickshell on the Legion

Select **Hyprland (uwsm-managed)** at the COSMIC login screen. Use your regular account and password. Save your work and log out of the previous graphical session first. Never start the TTY2 preview to enter this desktop.

This is a full login with your normal home, systemd user services, desktop entries, session bus and keyring. It uses the official Arch compositor and the patched Quickshell build with the glassy bar, menu, wallpaper, audio, media, tray, and status widgets. The built-in panel uses 150% scaling at 2560×1600 and 240 Hz. Hyprland rounds the workspace to 1707×1067. The profile sets `debug.disable_scale_checks` globally in Hyprland because the panel dimensions do not divide evenly by 1.5. Other outputs still default to their preferred mode at 1×. COSMIC retains its own display settings.

| Shortcut | Action |
| --- | --- |
| Super | Vicinae search. Try typing Agent, Chrome, Cider or Discord. |
| Super + Enter | Kitty in your home directory |
| Super + P | Display Settings (Panorama) |
| Fn + F5 / Fn + F6 | Lower / raise the built-in panel brightness by five percentage points |
| Super + N | Toggle Night Light |
| Super + Space | Desktop menu |
| Super + Tab | HyMission overview |
| Super + Shift + Space | Show or hide the bar |
| Super + Shift + S | Capture a region |
| Super + L | Lock |
| Alt + F10 | Confirm logout and return to the greeter |

The idle daemon requests a lock after ten minutes and before sleep. This profile leaves suspend timeouts and lid policy alone. To go back, select **COSMIC** on the login screen. A terminal in the managed session can also end it with `uwsm stop` after you save your work.

Click the battery percentage or icon for the power panel. Select **Power Saver**, **Balanced** or **Performance** with the mouse, or use the arrow keys and Enter. The underline marks the mode confirmed by `power-profiles-daemon`. The panel shows only supported modes and keeps battery readings available when the service is offline.

Watts measure battery charging or discharge. A plugged-in battery can show 0 W while the adapter powers the laptop. The panel also shows stored and full energy, voltage, charge cycles, charging mode and any time estimate supplied by UPower. Charging mode is read-only. The TTY2 preview keeps the original read-only status panel.

## Topbar controls

The regular Hyprland session opens controls in Quickshell. Click an icon again, click outside or press Escape to dismiss its panel. Click a different icon to switch panels. Right-click Wi-Fi or Bluetooth for **System status**.

- **Wi-Fi** shows the connected network, signal strength, security and nearby networks. Use **Refresh** to request a scan. Select **Connect** for a saved or open network, or enter a personal Wi-Fi password in the masked field. Escape cancels the password prompt first. Enterprise networks need an existing NetworkManager profile. The panel releases its scanner when closed.
- **Bluetooth** shows saved devices. Select **Forget**, then **Confirm**, to remove a saved pairing from this computer. Use **Scan for devices** and **Pair** to reconnect after putting the device in pairing mode. Scanning stops after 15 seconds or when the panel closes. **Turn on** clears a software block on the selected adapter if needed. Hardware blocks must be released separately. Pairing prompts that require confirmation or a PIN depend on a BlueZ agent.
- **Audio** shows output and input devices with independent sliders and mute buttons. Click a device to select it. Scrolling over the bar's speaker adjusts the volume. Right-click the speaker to toggle mute. The Legion speaker filter stays out of the device list.

The [launcher](legion-action) commands `legion-action wifi`, `legion-action bluetooth` and `legion-action audio` open the same panels. Wi-Fi uses Quickshell Networking with NetworkManager. Bluetooth uses BlueZ, `bluetoothctl`, `busctl` and `rfkill`. The [audio widget](../config/omarchy/plugins/thtkha.audio/BarWidget.qml) needs `quickControls` enabled in the regular layout and a working PipeWire connection. For missing devices, check `wpctl status` and the shell's `PIPEWIRE_RUNTIME_DIR`. The TTY2 preview retains its original behavior.

After installing changed widgets, run `regular/check-session` on a disposable display and check the live bar separately. If a plugin reload leaves old handlers in memory, restart just the bar with `systemctl --user restart legion-shell.service`. A bar restart turns Night Light off. No logout is needed.

The checked-in screenshot shortcut uses a region selector. The tap or drag behavior on my current machine comes from a local `~/.local/bin/legion-screenshot` helper.

## Hardware feedback

The [feedback service](legion.feedback/Service.qml) shows one popup at the bottom center of the focused screen. The compact layout uses a 100-pixel meter with 9 pixels of padding at the default theme scale. Holding a volume or brightness key updates the same bar. It disappears after 1.2 seconds, or 1.4 seconds for a power profile. It leaves keyboard focus and mouse clicks with the app underneath.

The popup follows speaker volume, speaker mute and microphone mute on the default PipeWire devices. **Fn + F5 / F6** shows the built-in panel percentage. **Fn + Space** shows the keyboard light as **Off**, **Low** or **High**. **Fn + Q** and the battery menu show the new power profile when Linux reports a change. Firmware handles the last two shortcuts. A key press that leaves the setting unchanged may stay silent.

The service uses the bundled Omarchy popup directly. Keep the separate `omarchy.osd` plugin disabled. To check the service, run `~/.local/share/legion-shell/qs/usr/bin/qs ipc -n -p ~/.local/share/legion-shell/omarchy/shell call osd state`. It returns `open` while the popup is visible and `closed` afterward.

## Night Light

Click the moon immediately to the right of the clock or press **Super + N**. An amber moon means the filter is on. Scroll up over the moon for a warmer tint or down for a cooler one. The range is 2500–5500 K in 250 K steps. Right-click resets the warmth to 4000 K. You can adjust the setting while the filter is off.

The bar remembers the warmth in `~/.local/state/omarchy/night-light-kelvin`. A login or a bar restart starts with the filter off. One [Hyprsunset](https://wiki.hypr.land/hypr-ecosystem/user/hyprsunset/) process covers the Hyprland outputs while enabled. Avoid enabling a second Hyprsunset service. The regular shell uses `/usr/bin/hyprsunset` when available and otherwise uses its private copy in `legion-shell/tools`.

## Display settings

Click the monitor icon beside the battery, press **Super + P**, or search for **Display Settings**. Right-click the monitor icon for System Status. [Panorama](https://github.com/arashonfire/panorama) runs separately from the bar and uses the same Quickshell runtime.

1. Press **I** to identify the screens. Drag them into their physical arrangement and choose each screen's resolution, refresh rate, scale, orientation or mirroring.
2. Select **Apply** and **Keep changes**. Unconfirmed layout changes revert after 15 seconds. Brightness changes take effect immediately.
3. Press **Ctrl + S** and save to keep the layout across reconnects and logins. Use **This monitor** for a uniquely identified screen that moves between ports. Use the port for otherwise indistinguishable monitors.
4. For different combinations of screens, open **Profiles** with **Ctrl + P**, add a name for the connected set and save. Panorama matches these sets on connection. The ordinary saved settings cover other combinations.

Panorama manages its section of `~/.config/hypr/monitors.lua`. The regular Hyprland config loads this file after the default monitor rules. Never replace a user's saved copy with the starter file when updating. View previous saves with `~/.local/bin/legion-action displays --backups`. Use **Undo save** or `~/.local/bin/legion-action displays --revert` to restore the previous file and reload Hyprland.

## First login

Run `~/.local/bin/legion-action status` in Kitty. Check the monitor, a bar and background, HyMission, the launcher, and the shell, idle, notification and authentication services. Open Chrome and confirm your usual account and bookmarks. Check Cider, Discord, the file chooser, and screen sharing. Verify Super+L and password unlock before leaving the machine unattended. Check that the secret service has the normal unlocked collection if apps appear signed out. Avoid signing in over a new empty profile or transferring preview data.

Use `journalctl --user -b -u legion-shell -u legion-launcher -u hypridle -u hyprpolkitagent -u xdg-desktop-portal-hyprland` for startup diagnostics. With a working terminal, use `systemctl --user restart legion-shell.service` to restart the bar alone. If login fails, return to the greeter and choose COSMIC. From a separate TTY first identify the affected session using `loginctl list-sessions` before stopping any session.

## Deployment and updates

Run [regular/stage-panorama](stage-panorama) before a fresh regular install. It fetches the pinned Panorama revision, applies [the scale adjustment](panorama-scale.patch) for this session's 2560×1600 panel at 150%, and runs the standalone tests if Node is installed. It stages the result in `~/.local/share/omarchy-shell-trial/panorama`. The regular installer copies it to `~/.local/share/legion-shell/panorama` and creates `~/.local/share/applications/legion-displays.desktop`. The TTY2 preview uses its existing read-only status widget. COSMIC retains its own display controls.

The one-time [installer](install) consumes the existing reviewed build outputs, verifies the Hyprland binary and Qt version, strips the overview's build search paths, and refuses to replace existing destinations. It copies into `~/.local/share/legion-shell`, `~/.local/bin/legion-action`, `~/.config/{hypr,omarchy,uwsm,vicinae,systemd/user,xdg-desktop-portal}`, and `~/.local/state/{omarchy,vicinae}`. No preview home, browser data, login files or keyring are used as input.

Before a fresh install, place a JPEG you want to use as the initial wallpaper at `~/.local/share/omarchy-shell-trial/source/wallpaper.jpg`. Personal wallpapers stay local.

The required desktop packages are `hyprland uwsm hyprlock hypridle hyprpolkitagent xdg-desktop-portal-hyprland mako grim slurp brightnessctl hyprsunset`. The verified helper tree can also provide `bin/hyprsunset` and its license. A fresh install can use system `jq inotify-tools gtk4-layer-shell`. This Legion used `regular/install --helpers <verified-package-tree>/usr` with the signed Arch helper archives matching the local repository hashes. Private copies of only the required tools and libraries are under `legion-shell/tools`. Each helper uses a scoped loader path. No global library path is exported. Rebuild HyMission with matching packages if the Hyprland version changes. Recheck Quickshell against Qt after system updates.

The [UWSM environment](uwsm/env-hyprland) is Hyprland-specific. The start hook calls `uwsm finalize`, then starts user units without enabling them globally. The units stop with the graphical session. The Hyprland-only portal file routes screen capture to the Hyprland backend, file picking to GTK and secrets to GNOME Keyring.

Run `regular/check-session` after deployment. It exercises the installed profile on disposable sockets, substitutes recorders for UWSM and the user manager, then starts the shell and launcher executables directly. This checks rendering, Wi-Fi, Bluetooth and audio panel clicks, the hardware popup and its timeout, the overview, night light, display editor, menu, terminal and the compositor's lock acknowledgement. Physical login, PAM unlock, keyring state, autostart, power transitions and screen sharing need a real login. The [UWSM manual](https://man.archlinux.org/man/uwsm.1.en) documents the session lifecycle.
