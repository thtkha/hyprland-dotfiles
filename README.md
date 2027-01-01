# Hyprland dotfiles

My Hyprland desktop on an Arch Linux Legion, with a custom Quickshell topbar and controls.

For the daily desktop, choose **Hyprland (uwsm-managed)** at the COSMIC login screen. See the [regular setup, shortcuts and troubleshooting](regular/README.md).

## What runs the desktop

| Component | Role | Configuration |
| --- | --- | --- |
| Hyprland | Compositor and window manager. It arranges windows and workspaces, handles shortcuts and gestures, and sets monitor layouts and animations. | [regular/hypr/](regular/hypr/) |
| Quickshell | Runs the Qt/QML shell that draws the topbar, wallpaper, desktop menu and popups for Bluetooth, Wi-Fi, sound and battery. This setup adapts the Omarchy shell and adds local widgets. | [Shell layout](regular/omarchy/shell.json), [widgets](config/omarchy/plugins/), [Bluetooth panel](regular/BluetoothPanel.qml) |
| Vicinae and HyMission | Vicinae opens application search with Super. The HyMission plugin shows the workspace overview with Super + Tab. | [Launcher settings](config/vicinae/), [overview build](scripts/build-overview) |

The [source and license notes](docs/port.md#sources-and-rebuilds) list the pinned upstream components. The project keeps generated runtimes and personal session data outside Git.

## TTY2 preview

A local Hyprland session for trying the other laptop’s desktop on stock Arch Linux. The bar, menu and workspaces use the Omarchy 4.6.1 shell. COSMIC stays on its original virtual terminal. The trial runs from a separate home and D-Bus session.

### Try it on this machine

1. Switch to **TTY2** with **Ctrl + Left Alt + F2**. On the Monka 3067, hold **Ctrl + Left Alt + Fn** and tap **2**.
2. Log in as your regular user and run `~/.local/bin/omarchy-trial`.
3. Press **Super** to search or **Super + Space** to open the desktop menu.
4. Save any work and press **Alt + F10** to exit. Type `exit` at the TTY2 prompt to log out. Use **Ctrl + Alt + F1** to return to COSMIC on this Legion.

**Keep this preview attended.** It has no locker or idle lock. Super + L displays a warning. Exiting stops applications launched from the preview, including their detached children. The terminal starts in `~/.local/share/omarchy-shell-trial/home` on the host. Its Pictures folder holds region captures.

### Apps and profiles

The preview has its own persistent home. **Google Chrome (Trial profile)** opens a separate browser profile. Bookmarks, history, extensions and signed-in accounts from the regular desktop stay there. This is expected. Avoid signing into personal accounts in the preview, which has a private session bus without the normal keyring. Close apps normally before exiting.

Vicinae and apps launched from it can use the network, including localhost for Cider’s interface. Cider uses its own preview settings and may show onboarding or a default-settings warning. The tray and media controls see apps on the preview bus. Audio uses the real laptop output. Adjusting the volume here also affects COSMIC.

For an eventual daily login, see [the profile and keyring checks](docs/port.md#daily-login-checks). This launcher always stays a preview.

### Controls

Kitty uses a private [COSMIC Dark profile](config/kitty/kitty.conf) with a hidden tab bar. Ctrl + Shift + T opens a separate window. The trial copies the profile to its own home on first use and preserves later edits.

| Input | Effect |
| --- | --- |
| Tap left Super | Toggle Vicinae application search |
| Super + Space / Enter | Desktop menu / Kitty |
| Super + Tab / Escape | Workspace overview / dismiss |
| Super + 1 through 0 | Choose one of ten slots on the focused display |
| Super + Shift + number | Move the active window and follow |
| Super + Shift + Alt + number | Move the window and stay |
| Super + Ctrl + Left / Right | Previous / next slot on this display |
| Super + arrow / Super + Shift + arrow | Focus / swap |
| Super + Alt + L | Switch between dwindle and scrolling |
| Super + Alt + S / Super + S | Send to scratchpad / toggle it |
| Super + Shift + Space / Super + Shift + S | Hide or show the bar / capture a region |
| Super + Q / Alt + F10 | Close a window / exit the desktop |
| Click a Bluetooth, network, display or battery icon | Show hardware readings, including CPU, memory and backlight |
| Scroll on the speaker / right-click it | Adjust output in 5% steps / mute or unmute |
| Click the cloud | Search for a city, with no automatic location lookup |
| Click the updates icon, when shown | Recheck the cached Arch package list |
| Three-finger swipe | Move focus by direction |
| Four fingers horizontally / vertically | Switch workspaces / toggle overview |

[Full bindings](config/hypr/hyprland.lua) · [Gestures](config/hypr/input.lua) · [Animations](config/hypr/looknfeel.lua) · [Porting notes](docs/port.md)

### Build or test

For the configured machine, `bin/omarchy-trial --check` validates the Lua profile. Run `tests/verify-host` from COSMIC to exercise the shell in a private virtual KWin session and compare selected host settings before and after. Neither command switches virtual terminals.

Use `tests/verify-host --smoke-apps` for the connected variant. It requires installed Chrome, Cider, `pactl` and an available audio output. It tests app launches on the virtual desktop with a temporary home. It leaves sign-in and playback alone. The regular test keeps Vicinae offline.

To build from a checkout on a compatible x86-64 Arch host, run the following in the repository as a regular user.

```bash
scripts/setup
```

Setup needs current Arch sync databases and keyring, base development tools, CMake, Git, Qt 6 development files, GTK4, Wayland headers and scanner, libxkbcommon, Kitty, KWin, ImageMagick, Python, Pillow and setpriv. It uses existing system libraries and a private staging tree. The offline Vicinae check requires unprivileged user and network namespaces. Setup checks signed Arch packages, downloads pinned source or release archives, builds the native components, runs the checks and links the launcher. No system package transaction, login-manager entry or kernel change is part of setup.

If a Qt update causes a version mismatch, close the preview, move the generated `qs-runtime` and `qs-build` directories under the trial data directory aside, then rerun setup. The plugin build checks the Hyprland commit. Review the pin and rebuild both together if Arch moves ahead.

### Data and removal

All generated files live under `~/.local/share/omarchy-shell-trial/`. The Git tree contains the reviewed configuration and build scripts. Keep the private profile, wallpaper, screenshots, package archives, and binaries outside Git. A new clone uses a dark gradient until a local JPEG is present at `source/wallpaper.jpg` before the first launch.

- `home/` is seeded on first TTY2 launch. Existing files are preserved on later launches. The smoke test uses a fresh temporary home.
- `logs/latest-smoke/` and `logs/latest-tty/` point to each mode’s most recent diagnostic directory.
- `runtime/`, `qs-runtime/`, `overview/`, `launcher/` and `omarchy/` hold the staged software. Build caches are disposable after the build completes.

To disable the command, exit the trial and unlink `~/.local/bin/omarchy-trial` after confirming its target with `readlink`. Keep the Git checkout and data directory for a reversible rollback. Before deleting the data directory, inspect `home/`, `source/`, and the logs for files you want to keep. No desktop service needs disabling.
