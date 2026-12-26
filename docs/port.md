# Porting notes

This is a stock Arch preview. The source machine was inspected read-only. Its Omarchy shell, stock shell configuration and default Hyprland modules matched the pinned upstream tree by file count and SHA-256 digest. The hardware profile, autostart, desktop services, program binaries and account data stay separate.

## What came across

- The laptop’s customized `thtkha.bar`, media and tray plugins, with unneeded command execution removed. The layout retains workspace numbers, media controls, the centered clock, world times, keyboard layout and the private tray. The menu icon is absent. Super + Space still opens the upstream menu UI with a small list of local actions.
- The active palette, black glass bar at 55% opacity, 32-pixel height, 12-pixel base font, blur, dimming, zero gaps and borders, square corners, spring animations, 94% pop-in, workspace slide and scratchpad effects. A private copy of the active JPEG is used when available.
- The source’s personal Super shortcuts, repeated three-finger directional focus at threshold 95 and four-finger workspace and overview gestures. The hardware-specific output names and scale from the source laptop were omitted. The preview requests the preferred mode and scale 1, with automatic placement. The mouse sensitivity profile applies only to the matching DeathAdder.
- The source reported 254 bindings. This trial defines 83 keyboard and mouse bindings. It omits application-specific shortcuts, power control, updates, hardware actions and the source’s session management. It uses COSMIC Terminal, switches layouts between dwindle and scrolling, and leaves floating titlebars out.
- The laptop’s overview shortcut referred to a plugin that was absent from the live plugin list. The local build targets the exact staged Hyprland revision. A [small source patch](../scripts/overview/monitor-workspace-slots.patch) extends the grid strip with slots 1–5 of each monitor’s ten-workspace block.

## Boundaries

The preview uses a private HOME, runtime directory and D-Bus session. The bus intentionally has no service activation directories, which can produce portal warnings. Local plugin paths also produce scanner notices. A prompt at a terminal in the trial still runs as the same Linux account. This arrangement isolates settings and session traffic and provides no filesystem security boundary.

Only the background, menu, bar and reviewed widgets are discoverable in the staged shell. The lock and notification services, polkit agent, automatic updates, power actions, dock, weather, local-model controls, and global environment imports stay off. The media controls and tray see the preview bus only. COSMIC audio controls, notifications, screen sharing and lock/unlock are outside this preview.

Vicinae runs as an application search server in a separate network namespace. Its currency refresh may log an offline error. Applications started through it inherit that network restriction. A terminal opened through Super + Enter uses the normal network. Neither route loads the user’s usual shell profile. The TTY2 launcher refuses to start from a GUI terminal.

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

1. Confirm TTY2 acquisition, display order, panel scaling and legibility on the built-in panel, HDMI and DisplayPort.
2. Check both keyboards, the three-finger focus gesture, four-finger overview and workspace switching. Use the actual trackpad for these checks.
3. On each display click a numbered slot, switch with Super + number, then move a window. With saved work, reconnect an external display and verify the bar and focus.
4. Save work, press Alt + F10, log out of the TTY and return to COSMIC. Keep a separate daily-login integration decision until locking, authentication, audio and portals have been tested.
