# Hyprland with Quickshell on the Legion

Select **Hyprland (uwsm-managed)** at the COSMIC login screen. Use your regular account and password. Save your work and log out of the previous graphical session first. Never start the TTY2 preview to enter this desktop.

This is a full login with your normal home, systemd user services, desktop entries, session bus and keyring. It uses the official Arch compositor and the patched Quickshell build with the glassy bar, menu, wallpaper, audio, media, tray, and status widgets. The built-in panel uses 150% scaling at 2560×1600 and 240 Hz. Hyprland rounds the workspace to 1707×1067. The profile sets `debug.disable_scale_checks` globally in Hyprland because the panel dimensions do not divide evenly by 1.5. Other outputs still default to their preferred mode at 1×. COSMIC retains its own display settings.

| Shortcut | Action |
| --- | --- |
| Super | Vicinae search. Try typing Agent, Chrome, Cider or Discord. |
| Super + Enter | Kitty in your home directory |
| Super + Space | Desktop menu |
| Super + Tab | HyMission overview |
| Super + Shift + Space | Show or hide the bar |
| Super + Shift + S | Capture a region |
| Super + L | Lock |
| Alt + F10 | Confirm logout and return to the greeter |

The idle daemon requests a lock after ten minutes and before sleep. This profile leaves suspend timeouts and lid policy alone. To go back, select **COSMIC** on the login screen. A terminal in the managed session can also end it with `uwsm stop` after you save your work.

The speaker widget shows the default output volume even when muted. Scroll to adjust the volume or right-click to toggle mute. If it says “Audio output unavailable”, compare `wpctl get-volume @DEFAULT_AUDIO_SINK@` with the shell's PipeWire connection. The regular shell passes the runtime directory to the widget when the default socket exists and preserves any explicit `PIPEWIRE_RUNTIME_DIR`. The offline test seat has no audio socket.

## First login

Run `~/.local/bin/legion-action status` in Kitty. Check the monitor, a bar and background, HyMission, the launcher, and the shell, idle, notification and authentication services. Open Chrome and confirm your usual account and bookmarks. Check Cider, Discord, the file chooser, and screen sharing. Verify Super+L and password unlock before leaving the machine unattended. Check that the secret service has the normal unlocked collection if apps appear signed out. Avoid signing in over a new empty profile or transferring preview data.

Use `journalctl --user -b -u legion-shell -u legion-launcher -u hypridle -u hyprpolkitagent -u xdg-desktop-portal-hyprland` for startup diagnostics. With a working terminal, use `systemctl --user restart legion-shell.service` to restart the bar alone. If login fails, return to the greeter and choose COSMIC. From a separate TTY first identify the affected session using `loginctl list-sessions` before stopping any session.

## Deployment and updates

The one-time [installer](install) consumes the existing reviewed build outputs, verifies the Hyprland binary and Qt version, strips the overview's build search paths, and refuses to replace existing destinations. It copies into `~/.local/share/legion-shell`, `~/.local/bin/legion-action`, `~/.config/{hypr,omarchy,uwsm,vicinae,systemd/user,xdg-desktop-portal}`, and `~/.local/state/{omarchy,vicinae}`. No preview home, browser data, login files or keyring are used as input.

The required desktop packages are `hyprland uwsm hyprlock hypridle hyprpolkitagent xdg-desktop-portal-hyprland mako grim slurp brightnessctl`. A fresh install can use system `jq inotify-tools gtk4-layer-shell`. This Legion used `regular/install --helpers <verified-package-tree>/usr` with the signed Arch helper archives matching the local repository hashes. Private copies of only the required tools and libraries are under `legion-shell/tools`. Each helper uses a scoped loader path. No global library path is exported. Rebuild HyMission with matching packages if the Hyprland version changes. Recheck Quickshell against Qt after system updates.

The [UWSM environment](uwsm/env-hyprland) is Hyprland-specific. The start hook calls `uwsm finalize`, then starts user units without enabling them globally. The units stop with the graphical session. The Hyprland-only portal file routes screen capture to the Hyprland backend, file picking to GTK and secrets to GNOME Keyring.

Run `regular/check-session` after deployment. It exercises the installed profile on disposable sockets, substitutes recorders for UWSM and the user manager, then starts the shell and launcher executables directly. This checks rendering, the overview, menu, terminal and the compositor's lock acknowledgement. Physical login, PAM unlock, keyring state, autostart, power transitions and screen sharing need a real login. The [UWSM manual](https://man.archlinux.org/man/uwsm.1.en) documents the session lifecycle.
