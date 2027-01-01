# My Hyprland dotfiles

I run this setup on a Lenovo Legion with Arch Linux. It started with the bar and menus I liked from Omarchy on my other laptop. I kept that feel and added controls for Wi-Fi, Bluetooth, audio, battery power, and Night Light.

## What runs the desktop

**Hyprland** handles my windows, workspaces, monitors, shortcuts, and gestures. **Quickshell** draws the bar, wallpaper, menus, and popups. I use **Vicinae** to find apps and **HyMission** for the workspace overview.

I choose **Hyprland (uwsm-managed)** at the COSMIC login screen for my daily session. The [daily setup guide](regular/README.md) covers installation and shortcuts. The [Hyprland config](regular/hypr/), [bar layout](regular/omarchy/shell.json), and [Quickshell widgets](config/omarchy/plugins/) are good places to start if you want to see how it fits together. The [porting notes](docs/port.md#sources-and-rebuilds) list the upstream versions and licenses.

## TTY2 preview

I kept the original preview for trying changes in a separate session. It runs with its own home and D-Bus session alongside COSMIC.

1. Switch to **TTY2** with **Ctrl + Left Alt + F2**. On the Monka 3067, hold **Ctrl + Left Alt + Fn** and tap **2**.
2. Log in normally and run `~/.local/bin/omarchy-trial`.
3. Tap **Super** to find an app or press **Super + Space** for the desktop menu.
4. Save your work, press **Alt + F10** to exit, then type `exit` at the TTY prompt. Use **Ctrl + Alt + F1** to go back to COSMIC on this laptop.

Keep the preview attended. It has no screen locker, and exiting closes the apps you opened there, including detached processes. The preview has its own Chrome profile and Cider settings, so a first-run screen is normal. Cider can still reach its service on localhost, and the media controls see apps on the preview bus. Changing the volume affects COSMIC too, since the preview uses the laptop’s audio output. I keep personal sign-ins in my daily session with its regular keyring.

### Preview shortcuts

| Shortcut | What it does |
| --- | --- |
| Super / Super + Enter | Open app search / Kitty |
| Super + Space / Super + Tab | Open the desktop menu / workspace overview |
| Super + 1–9 or 0 | Switch to one of ten workspaces on the focused display |
| Super + Shift + number | Move the active window and follow it |
| Super + Shift + Alt + number | Move the window and stay on this workspace |
| Super + Ctrl + Left / Right | Move to the previous or next workspace on this display |
| Super + arrow / Super + Shift + arrow | Change focus / swap windows |
| Super + Alt + L | Switch between dwindle and scrolling |
| Super + Alt + S / Super + S | Send a window to the scratchpad / show it |
| Super + Shift + Space / Super + Shift + S | Toggle the bar / capture a region |
| Super + Q / Alt + F10 | Close a window / exit the preview |
| Three-finger swipe | Move focus |
| Four-finger swipe | Switch workspaces horizontally or toggle the overview vertically |

I use a [COSMIC Dark Kitty profile](config/kitty/kitty.conf) with the tab bar hidden. **Ctrl + Shift + T** opens another window. The preview copies this profile on first launch and keeps later edits. Scroll on the speaker icon to change volume or right-click it to mute. The system panel shows CPU, memory, and backlight readings. Weather only looks up a city you choose, and the updates icon checks the local package list.

For the rest, see the [preview bindings](config/hypr/hyprland.lua), [gestures](config/hypr/input.lua), and [animations](config/hypr/looknfeel.lua).

### Build and test

On x86-64 Arch, run this from the checkout as your regular user.

```bash
scripts/setup
```

Setup verifies Arch packages and pinned downloads, builds the native components in a staging directory, and links the preview launcher. It uses the host’s Arch keyring and development tools. See the [build notes](docs/port.md#sources-and-rebuilds) for the version pins. The build needs CMake, Git, Qt 6 development files, GTK4, Wayland headers and scanner, libxkbcommon, Kitty, KWin, ImageMagick, Python with Pillow, and setpriv. The offline Vicinae test also needs unprivileged user and network namespaces.

- `bin/omarchy-trial --check` validates the Lua config.
- `tests/verify-host` starts the preview on a disposable virtual display and compares host settings before and after.
- `tests/verify-host --smoke-apps` also launches Chrome and Cider with a temporary home. It needs both apps, `pactl`, and an audio output.

Run the host checks from COSMIC. They use a virtual display, so you can stay logged in while they run.

If a Qt update breaks the preview, close it, move the staged `qs-runtime` and `qs-build` directories aside, and rerun setup. HyMission also needs to match the Hyprland version.

### Local files

The preview keeps its home, builds, and logs in `~/.local/share/omarchy-shell-trial/`. Look in `home/Pictures` for screenshots and `logs/latest-smoke` or `logs/latest-tty` for recent logs. To use your own wallpaper, put a JPEG at `source/wallpaper.jpg` under that directory before the first launch. The default is a dark gradient.

To remove the launcher, exit the preview and unlink `~/.local/bin/omarchy-trial` after checking its target with `readlink`. Keep the data directory if you want to save your preview home or use it again.
