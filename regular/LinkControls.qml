pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io

// Share the adapter and the command target across the monitor-specific bars.
Singleton {
  id: root
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property string bluetooth: !adapter ? "Unavailable"
    : adapter.state === BluetoothAdapterState.Blocked ? "Blocked" : adapter.enabled ? "On" : "Off"
  property var owner: null
  signal requested(string page, string monitor)

  function show(page) {
    const monitor = Hyprland.focusedMonitor
    requested(page, monitor ? monitor.name : "")
  }

  IpcHandler {
    target: "legion.links"
    function wifi(): void { root.show("wifi") }
    function bluetooth(): void { root.show("bluetooth") }
    function close(): void { if (root.owner) root.owner.close() }
    function state(): string { return root.owner ? root.owner.currentPage : "closed" }
  }
}
