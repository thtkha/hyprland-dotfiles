pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// One CTM client per compositor, shared by all bars. Disconnecting restores
// the identity matrix, so a disabled filter needs no background service.
Singleton {
  id: root

  readonly property bool active: filter.running
  readonly property int initial: 4000
  property int kelvin: initial
  property bool requested: false

  FileView {
    id: preference
    path: Quickshell.env("HOME") + "/.local/state/omarchy/night-light-kelvin"
    blockLoading: true
    printErrors: false
  }

  Component.onCompleted: {
    const saved = Number(preference.text())
    if (Number.isInteger(saved) && saved >= 2500 && saved <= 5500) kelvin = saved
  }

  function toggle() {
    requested = !requested
    if (requested) {
      filter.command = ["/usr/bin/setpriv", "--pdeathsig", "TERM",
                        Quickshell.env("LEGION_HYPRSUNSET"), "--temperature", String(kelvin)]
      filter.running = true
    } else {
      filter.running = false
    }
  }

  function adjust(steps) {
    const next = steps === 0 ? initial : Math.max(2500, Math.min(5500, kelvin - 250 * steps))
    if (next !== kelvin) {
      kelvin = next
      settle.restart()
    }
  }

  function failed() {
    if (!requested) return
    requested = false
    filter.running = false
    Quickshell.execDetached(["notify-send", "Night Light", "Hyprsunset could not apply the filter."])
  }

  Process {
    id: filter
    onExited: root.failed()
  }

  // Combine high-resolution wheel events before updating the display.
  Timer {
    id: settle
    interval: 120
    onTriggered: {
      preference.setText(root.kelvin + "\n")
      if (root.active && !update.running) {
        update.command = ["hyprctl", "hyprsunset", "temperature", String(root.kelvin)]
        update.running = true
      }
    }
  }

  Process {
    id: update
    onExited: function(code) {
      if (code !== 0) root.failed()
      else if (Number(command[3]) !== root.kelvin) settle.restart()
    }
  }

  IpcHandler {
    target: "legion.nightlight"
    function toggle(): void { root.toggle() }
    function warmer(): void { root.adjust(1) }
    function cooler(): void { root.adjust(-1) }
    function reset(): void { root.adjust(0) }
    function status(): string { return JSON.stringify({ active: root.active, kelvin: root.kelvin }) }
  }
}
