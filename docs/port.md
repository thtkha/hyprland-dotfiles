# Porting notes

This is a stock Arch preview. The source machine was inspected read-only. Its Omarchy shell, stock shell configuration and default Hyprland modules matched the pinned upstream tree by file count and SHA-256 digest. The hardware profile, autostart, desktop services, program binaries and account data stay separate.

## What came across

- The laptop’s customized `thtkha.bar`, media and tray plugins, with unneeded command execution removed. The layout retains workspace numbers, media controls, the centered clock, world times, keyboard layout and the private tray. The menu icon is absent. Super + Space still opens the upstream menu UI with a small list of local actions.
- The [bar overlay](../scripts/shell/bar-panels.patch) restores weather and pending Arch updates. City search uses Open-Meteo. The selected city can be sent to Open-Meteo and wttr.in for forecasts. Clearing the city stops forecast requests. The update icon appears only when the local pacman databases list upgrades. It never syncs databases or starts an upgrade.
- The right side follows the laptop’s order for Bluetooth, network, volume, displays and battery. One read-only sampler shares system readings across all bars. Bluetooth shows the radio block state. Network status uses physical connection and route information. The audio control uses the current PipeWire output. The source machine’s private agent usage, service indicators and Shure microphone controls are omitted.
- The active palette, black glass bar at 55% opacity, 32-pixel height, 12-pixel base font, blur, dimming, zero gaps and borders, square corners, spring animations, 94% pop-in, workspace slide and scratchpad effects. A private copy of the active JPEG is used when available.
- The source’s personal Super shortcuts, repeated three-finger directional focus at threshold 95 and four-finger workspace and overview gestures. The hardware-specific output names and scale from the source laptop were omitted. The preview requests the preferred mode and scale 1, with automatic placement. The mouse sensitivity profile applies only to the matching DeathAdder.
- The source reported 254 bindings. This trial defines 83 keyboard and mouse bindings. It omits application-specific shortcuts, power control, updates, hardware actions and the source’s session management. It uses COSMIC Terminal, switches layouts between dwindle and scrolling, and leaves floating titlebars out.
- The laptop’s overview shortcut referred to a plugin that was absent from the live plugin list. The local build targets the exact staged Hyprland revision. A [small source patch](../scripts/overview/monitor-workspace-slots.patch) extends the grid strip with slots 1–5 of each monitor’s ten-workspace block.

## Boundaries

The preview uses a private HOME, runtime directory and D-Bus session. The bus intentionally has no service activation directories, which can produce portal warnings. Local plugin paths also produce scanner notices. A prompt at a terminal in the trial still runs as the same Linux account. This arrangement isolates settings and session traffic and provides no filesystem security boundary.

Only the background, menu, bar and reviewed widgets are discoverable in the staged shell. The lock and notification services, polkit agent, automatic updates, power actions, dock, local-model controls and global environment imports stay off. Media controls and the tray see the preview bus only. The TTY2 session shares existing PipeWire and PulseAudio sockets where available. Volume actions affect the real output.

The first TTY2 test exposed an application launch failure. Vicinae ran in a network namespace without a usable loopback interface. Cider started twice but could not display its localhost-based interface. TTY2 and `--smoke-apps` now use normal networking. Only the default virtual test confines Vicinae to that network namespace. The TTY2 launcher refuses to start from a GUI terminal.

The [trial Chrome entry](../config/applications/google-chrome.desktop) is scoped to the preview’s XDG application directory. It visibly labels the profile and passes an explicit `--user-data-dir` inside the trial home. The original Chrome directory remains in the normal login. Keep credentials, cookies and keyrings out of the preview and Git.

## Daily login checks

1. Use a separate, normal desktop login with the existing user and home, regular XDG paths and session services. Keep the COSMIC login option available. Leave the trial launcher, its Chrome override and its private bus out of that session.
2. Verify backups, close Chrome and Cider normally and log out of the previous graphical session first. Never run two browser instances against the same writable data directory. Compare the profile path in `chrome://version` with the original login per [Chromium’s profile documentation](https://chromium.googlesource.com/chromium/src/+/main/docs/user_data_dir.md).
3. Check that the existing keyring unlocks and Chrome uses the same [password store](https://chromium.googlesource.com/chromium/src/+/main/docs/linux/password_storage.md). Confirm bookmarks, history, extensions, site sessions and saved sign-ins with the user without reading secrets. Stop and diagnose a mismatch before changing profile data.
4. Verify Cider’s account, settings, playback, media controls and tray. Check lock and unlock, audio devices, notifications, screen sharing, portals, and an uncomplicated return to COSMIC before recommending daily use.

## Sources and rebuilds

| Component | Source and verification |
| --- | --- |
| Omarchy shell and Lua modules | [4.6.1 source](https://github.com/omacom/omarchy/tree/9cf54d3968224fa84cb3e8e8c326b62a0f6f4a6c), archive hash in [stage-shell](../scripts/stage-shell), [license](../LICENSE.omarchy) |
| Hyprland and dependencies | [stage-arch](../scripts/stage-arch) resolves the host’s Arch metadata and verifies package signatures with the installed keyring. The tested compositor is 0.57.2 at commit `11cbc6c5`. |
| Quickshell | [Source commit](https://github.com/quickshell-mirror/quickshell/tree/2b4501a282689792b62e94f3fb30d8f512324fe6) and [Omarchy patches](https://github.com/omacom/omarchy-pkgs/tree/44cd6b25d969f61279633adf571f4d8dc99b3211/pkgbuilds/quickshell). The pinned recipe is release 16, one packaging revision after the source laptop’s release 15. Built against Qt 6.12.1. |
| HyMission | [0.13.0 for Hyprland 0.57.2](https://github.com/gfhdhytghd/hymission/tree/8eec039db1b6f22a7ea569ec62e484daa5a44ae3), [build and tests](../scripts/build-overview), [license](../LICENSE.hymission) |
| Vicinae | [0.31.2 portable release](https://github.com/vicinaehq/vicinae/releases/tag/v0.31.2), checksum and extraction allowlist in [stage-launcher](../scripts/stage-launcher) |
| Synthetic input for tests | [Wayland protocol sources and notices](../tests/input-protocols/README.md) |

Use `scripts/collect-profile --help` for another private source snapshot. It requires an already trusted SSH host key and an empty destination outside Git. Review selected files before porting changes. The launcher never executes a source laptop’s startup scripts.

After changing the menu or shell overlay, rerun `scripts/stage-shell`. Rebuild Vicinae settings with `scripts/stage-launcher`. Changes under `config/hypr` and the reviewed plugins reach every fresh smoke test. Existing TTY2 home files are preserved. Compare them before merging changes.

## Physical checks still needed

The user opened the first build on TTY2. The revised bar, Chrome label and Cider launch have been tested on virtual outputs. The physical checks below remain.

1. Confirm the revised controls, Cider setup screen, display order, panel scaling and legibility on the built-in panel, HDMI and DisplayPort.
2. Check both keyboards, the three-finger focus gesture, four-finger overview and workspace switching. Use the actual trackpad for these checks.
3. On each display click a numbered slot, switch with Super + number, then move a window. With saved work, reconnect an external display and verify the bar and focus.
4. Save work, press Alt + F10, log out of the TTY and return to COSMIC. Keep a separate daily-login integration decision until locking, authentication, audio and portals have been tested.
