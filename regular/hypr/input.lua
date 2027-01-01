hl.config({
  input = {
    kb_layout = "us",
    kb_model = "pc105+inet",
    kb_options = "terminate:ctrl_alt_bksp",
    repeat_delay = 600,
    repeat_rate = 25,
    follow_mouse = 2,
    float_switch_override_focus = 0,
    touchpad = {
      natural_scroll = true,
      clickfinger_behavior = true,
      scroll_factor = 0.4,
    },
  },
  general = { no_focus_fallback = true },
  binds = { window_direction_monitor_fallback = false },
  cursor = { no_warps = true },
  gestures = {
    workspace_swipe_distance = 100,
    workspace_swipe_cancel_ratio = 0.20,
    workspace_swipe_min_speed_to_force = 15,
  },
})

hl.device({
  name = "razer-razer-deathadder-essential",
  sensitivity = -0.25,
  accel_profile = "flat",
})

-- LXDDZ USB receiver, pointer interface only.
hl.device({
  name = "lxddz-2.4g-wireless-device-1",
  sensitivity = -0.30,
})

hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })

local focus_x, focus_y = 0, 0
hl.gesture({ fingers = 3, direction = "swipe", action = {
  start = function() focus_x, focus_y = 0, 0 end,
  update = function(event)
    focus_x = focus_x + event.delta.x
    focus_y = focus_y + event.delta.y
    local horizontal = math.abs(focus_x)
    local vertical = math.abs(focus_y)
    if math.max(horizontal, vertical) < 95 then return end
    local direction
    if horizontal > vertical then
      direction = focus_x < 0 and "l" or "r"
    else
      direction = focus_y < 0 and "u" or "d"
    end
    focus_x, focus_y = 0, 0
    hl.dispatch(hl.dsp.focus({ direction = direction }))
  end,
  finish = function() end,
} })

local mission = hl.plugin and hl.plugin.hymission
if mission then
  hl.config({ plugin = { hymission = {
    layout_engine = "grid",
    workspace_strip_anchor = "top",
    vim_keys = 1,
    stage_empty_slots = 5,
    only_active_monitor = 0,
    only_active_workspace = 1,
  } } })
  mission.gesture({ fingers = 4, direction = "vertical", action = "toggle" })
  return function() mission.toggle() end
end

local function fallback()
  hl.exec_cmd('"$HOME/.local/bin/legion-action" overview')
end

hl.gesture({ fingers = 4, direction = "vertical", action = fallback })
return fallback
