-- Load only the upstream helpers and monitor workspace module in this trial.
local omarchy_path = assert(os.getenv("OMARCHY_PATH"), "OMARCHY_PATH is required")
dofile(omarchy_path .. "/default/hypr/bootstrap.lua")

o = {}
require("default.hypr.helpers")
local workspaces = require("default.hypr.monitor-workspaces")

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
require("hypr.looknfeel")
local overview = require("hypr.input")

local bind = o.bind
bind("ALT + F10", "Exit the trial", hl.dsp.exit())
bind("SUPER + SUPER_L", "App search", "trial-action launcher", { release = true })
bind("SUPER + SPACE", "Desktop menu", "trial-action menu")
bind("SUPER + RETURN", "Terminal", "trial-action terminal")
bind("SUPER + SHIFT + SPACE", "Toggle the bar", "trial-action bar")
bind("SUPER + SHIFT + S", "Screenshot", "trial-action screenshot")
bind("SUPER + L", "Lock", "trial-action lock")
bind("SUPER + TAB", "Toggle workspace overview", overview)

bind("SUPER + Q", "Close window", hl.dsp.window.close())
bind("SUPER + W", "Close window", hl.dsp.window.close())
bind("SUPER + J", "Toggle window split", hl.dsp.layout("togglesplit"))
bind("SUPER + T", "Toggle floating window", hl.dsp.window.float({ action = "toggle" }))
bind("SUPER + F", "Fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + ALT + F", "Maximize window", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind("SUPER + S", "Toggle scratchpad", hl.dsp.workspace.toggle_special("scratchpad"))
bind("SUPER + ALT + S", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
bind("SUPER + G", "Toggle window grouping", hl.dsp.group.toggle())
bind("SUPER + ALT + G", "Move window out of group", hl.dsp.window.move({ out_of_group = true }))
bind("SUPER + ALT + TAB", "Next window in group", hl.dsp.group.next())
bind("SUPER + ALT + SHIFT + TAB", "Previous window in group", hl.dsp.group.prev())
bind("ALT + TAB", "Focus next window", hl.dsp.window.cycle_next())
bind("ALT + SHIFT + TAB", "Focus previous window", hl.dsp.window.cycle_next({ next = false }))
bind("CTRL + ALT + TAB", "Focus next monitor", hl.dsp.focus({ monitor = "+1" }))
bind("CTRL + ALT + SHIFT + TAB", "Focus previous monitor", hl.dsp.focus({ monitor = "-1" }))
bind("SUPER + mouse:272", "Drag window", hl.dsp.window.drag(), { mouse = true })
bind("SUPER + mouse:273", "Resize window", hl.dsp.window.resize(), { mouse = true })

for _, direction in ipairs({
  { key = "LEFT", name = "left", code = "l" },
  { key = "RIGHT", name = "right", code = "r" },
  { key = "UP", name = "up", code = "u" },
  { key = "DOWN", name = "down", code = "d" },
}) do
  bind("SUPER + " .. direction.key, "Focus " .. direction.name, hl.dsp.focus({ direction = direction.code }))
  bind("SUPER + SHIFT + " .. direction.key, "Swap window " .. direction.name, hl.dsp.window.swap({ direction = direction.code }))
  bind("SUPER + ALT + " .. direction.key, "Move window into group " .. direction.name, hl.dsp.window.move({ into_group = direction.code }))
  bind("SUPER + SHIFT + CTRL + " .. direction.key, "Move window to monitor " .. direction.name, workspaces.move_window_to_monitor(direction.code))
  bind("SUPER + SHIFT + ALT + " .. direction.key, "Move workspace to monitor " .. direction.name, workspaces.move_to_monitor(direction.code))
end

for slot = 1, workspaces.slots do
  local key = "code:" .. tostring(slot + 9)
  bind("SUPER + " .. key, "Switch to workspace " .. slot, workspaces.focus(slot))
  bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. slot, workspaces.move_window(slot))
  bind("SUPER + SHIFT + ALT + " .. key, "Send window to workspace " .. slot, workspaces.move_window(slot, false))
end

local function step_workspace(delta)
  return function()
    local monitor = hl.get_active_monitor()
    local active = hl.get_active_workspace()
    if not monitor or not active then return end
    local slot = (active.id or 0) - workspaces.workspace_id(monitor, 1) + 1
    slot = slot >= 1 and slot <= workspaces.slots and slot or 1
    local next_slot = (slot - 1 + delta) % workspaces.slots + 1
    hl.dispatch(workspaces.focus(next_slot))
  end
end

bind("SUPER + CTRL + LEFT", "Previous workspace", step_workspace(-1))
bind("SUPER + CTRL + RIGHT", "Next workspace", step_workspace(1))
bind("SUPER + SHIFT + TAB", "Previous occupied workspace", hl.dsp.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + TAB", "Former workspace", hl.dsp.focus({ workspace = "previous_per_monitor" }))
bind("SUPER + mouse_down", "Next occupied workspace", hl.dsp.focus({ workspace = "m+1" }))
bind("SUPER + mouse_up", "Previous occupied workspace", hl.dsp.focus({ workspace = "m-1" }))

local workspace_layouts = {}
function o.trial_cycle_layout(monitor_name)
  return function()
    local monitor = monitor_name and hl.get_monitor(monitor_name)
    if monitor_name and not monitor then return end
    if monitor and not monitor.focused then hl.dispatch(hl.dsp.focus({ monitor = monitor.name })) end
    local workspace = hl.get_active_workspace()
    if not workspace or not workspace.id or workspace.id < 1 then return end
    local previous_rule = workspace_layouts[workspace.id]
    if previous_rule then previous_rule:set_enabled(false) end
    local layout = workspace.tiled_layout == "scrolling" and "dwindle" or "scrolling"
    workspace_layouts[workspace.id] = hl.workspace_rule({ workspace = tostring(workspace.id), layout = layout })
  end
end
bind("SUPER + ALT + L", "Toggle workspace layout", o.trial_cycle_layout())

hl.on("hyprland.start", function()
  hl.exec_cmd("trial-action start")
end)
