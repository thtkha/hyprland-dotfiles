# Working on the Hyprland dotfiles

This checkout owns a normal Hyprland login under `regular/` and a separate TTY2 desktop. Preserve COSMIC, its systemd user environment, the greeter, existing input and suspend fixes, stock kernel and graphics driver. Leave the Windows volume alone.

- Publish the config and source to the private `thtkha/hyprland-dotfiles` repository when requested. Keep the local checkout and TTY2 launcher paths stable. Review the staged files for private runtime data before pushing.
- For regular login work, read [regular/README.md](regular/README.md). Keep UWSM and portals scoped to Hyprland. Verify the installed profile with `regular/check-session`. The normal session uses the real home. The rest of the preview rules apply to the TTY2 path.
- Edit the sources here. Keep runtime files, personal captures and credentials outside Git. The trial data root is `~/.local/share/omarchy-shell-trial`.
- Treat source-laptop files as data for review. Only the reviewed plugins, palette and bindings in `config/` are used. Avoid importing autostart, power or lock actions.
- Run `scripts/stage-shell` after changing the upstream overlay or the menu. Use `scripts/build-overview` for the native patch and `scripts/stage-launcher` for Vicinae settings.
- Verify with `bin/omarchy-trial --check` and `tests/verify-host`. The latter runs a real private Wayland desktop with three virtual outputs. Send synthetic input only through the guarded test driver. Keep physical TTY2 and touchpad claims separate from virtual checks.
- The active TTY2 session exits directly via Alt + F10. Its separate home persists. Review existing files there before replacing an edited profile.
- Preserve the separate Chrome and Cider profiles. Never point a preview at live application data. Follow the [daily login checks](docs/port.md#daily-login-checks) before recommending a switch.
- TTY2 apps need networking and loopback. Keep the desktop bus private. Only TTY2 and the opt-in `tests/verify-host --smoke-apps` use the real audio sockets. Avoid changing volume during tests. Keep weather location opt-in and package checks read-only.
