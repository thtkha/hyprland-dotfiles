hl.config({
  general = {
    layout = "dwindle",
    gaps_in = 0,
    gaps_out = 0,
    border_size = 0,
    resize_on_border = true,
    extend_border_grab_area = 8,
    hover_icon_on_border = true,
    allow_tearing = false,
    col = {
      active_border = "rgb(58905a)",
      inactive_border = "rgba(595959aa)",
    },
  },
  decoration = {
    rounding = 0,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    blur = { enabled = true, size = 4, passes = 2 },
    shadow = { enabled = false },
    dim_inactive = true,
    dim_strength = 0.10,
  },
  animations = { enabled = true },
  dwindle = { preserve_split = true, force_split = 2 },
  scrolling = { column_width = 0.49 },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    background_color = "rgb(000000)",
    force_default_wallpaper = -1,
    focus_on_activate = true,
  },
})

hl.layer_rule({
  name = "omarchy-bar-glass",
  match = { namespace = "^omarchy-bar$" },
  blur = true,
  ignore_alpha = 0.3,
  no_anim = true,
})
hl.layer_rule({
  match = { namespace = "^(omarchy-menu|omarchy-background)$" },
  no_anim = true,
})
hl.window_rule({
  match = { class = ".*[Vv]icinae.*" },
  float = true,
  center = true,
  focus_on_activate = true,
})

-- Keep the display in its current color mode when Chrome enters or leaves fullscreen.
hl.window_rule({
  name = "legion-chrome-stable-color",
  match = { class = "^google-chrome$" },
  no_auto_hdr = true,
})

hl.curve("systemSpring", { type = "spring", mass = 1.6, stiffness = 800, dampening = 68 })
hl.curve("firmFade", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })

for _, entry in ipairs({
  { "windows", 2.5, "popin 94%" },
  { "windowsIn", 2.6, "popin 94%" },
  { "windowsOut", 1.5, "popin 94%" },
  { "windowsMove", 3.0 },
  { "workspaces", 3.0, "slide" },
  { "specialWorkspace", 3.0, "slidevert" },
  { "layers", 2.0, "popin 94%" },
  { "layersIn", 2.0, "popin 94%" },
  { "layersOut", 1.5, "popin 94%" },
}) do
  hl.animation({ leaf = entry[1], speed = entry[2], style = entry[3], enabled = true, spring = "systemSpring" })
end

for _, entry in ipairs({
  { "global", 2.0 },
  { "border", 1.5 },
  { "fade", 1.5 },
  { "fadeIn", 1.5 },
  { "fadeOut", 1.3 },
  { "fadeSwitch", 1.2 },
  { "fadeShadow", 1.2 },
  { "fadeDim", 1.5 },
  { "fadeLayers", 1.5 },
  { "fadePopups", 1.5 },
}) do
  hl.animation({ leaf = entry[1], speed = entry[2], enabled = true, bezier = "firmFade" })
end

hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 3.0, bezier = "easeOutQuint", style = "slide top" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 2.0, bezier = "easeOutQuint", style = "slide bottom" })
hl.animation({ leaf = "monitorAdded", enabled = false })
