pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  implicitHeight: content.implicitHeight

  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property bool powered: adapter !== null && adapter.enabled
  readonly property bool blocked: adapter !== null && adapter.state === BluetoothAdapterState.Blocked
  readonly property bool changingPower: adapter !== null && (adapter.state === BluetoothAdapterState.Enabling
    || adapter.state === BluetoothAdapterState.Disabling)
  readonly property var devices: adapter && adapter.devices ? adapter.devices.values : []
  readonly property var rows: {
    if (!root.powered) return []
    const result = []
    for (const device of root.devices) {
      if (!device) continue
      const saved = device.paired || device.bonded || device.trusted
      const known = saved || device.connected
      const name = (device.name || device.deviceName || "").trim()
      if (!known && (!root.showNearby || !name || name === device.address
          || /^(?:[0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(name))) continue
      // Copy values into rows so a removed BlueZ device cannot invalidate a delegate.
      result.push({
        path: device.dbusPath,
        label: name || "Bluetooth device",
        connected: device.connected,
        known: known,
        saved: saved,
        blocked: device.blocked,
        battery: device.connected && device.batteryAvailable ? Math.round(device.battery * 100) : -1
      })
    }
    return result.sort((a, b) => Number(b.connected) - Number(a.connected)
      || Number(b.known) - Number(a.known) || a.label.localeCompare(b.label))
  }
  readonly property var forgetRow: rows.find(row => row.saved && row.path === pendingForget)
  readonly property var controls: {
    const list = []
    if (powerButton.enabled) list.push("power")
    if (scanButton.enabled) list.push("scan")
    if (!action.running) {
      for (const row of root.rows) {
        if (!row.blocked || root.pendingForget === row.path) list.push(row.path)
        if (row.saved) list.push(row.path + "/forget")
      }
    }
    return list
  }
  property string cursor: ""
  property string notice: ""
  property bool showNearby: false
  property bool stoppingScan: false
  property string pendingAdapter: ""
  property string pendingForget: ""

  function move(delta) {
    if (controls.length === 0 || !delta) return
    const from = controls.indexOf(cursor)
    const to = from < 0 ? (delta < 0 ? controls.length - 1 : 0)
      : Math.max(0, Math.min(controls.length - 1, from + delta))
    cursor = controls[to]
    if (pendingForget && cursor !== pendingForget && cursor !== pendingForget + "/forget") pendingForget = ""
    const rowIndex = rows.findIndex(row => row.path === cursor || row.path + "/forget" === cursor)
    if (rowIndex >= 0) deviceList.positionViewAtIndex(rowIndex, ListView.Contain)
  }

  function activate(clicked = false) {
    if (!controls.includes(cursor)) return
    if (cursor === "power") changePower()
    else if (cursor === "scan") toggleScan()
    else if (cursor.endsWith("/forget")) forgetDevice(cursor.slice(0, -7), clicked)
    else if (cursor === pendingForget) {
      pendingForget = ""
      cursor = ""
    }
    else changeDevice(cursor)
  }

  function changePower() {
    if (!powerButton.enabled || !adapter) return
    pendingForget = ""
    if (scan.running) endScan()
    notice = ""
    if (blocked && !powered) {
      pendingAdapter = adapter.dbusPath
      readSwitch.running = true
    } else {
      setPowered(!powered)
    }
  }

  function setPowered(enabled) {
    action.label = enabled ? "turn Bluetooth on" : "turn Bluetooth off"
    action.path = ""
    action.command = ["/usr/bin/busctl", "--system", "--timeout=8s", "set-property",
      "org.bluez", adapter.dbusPath, "org.bluez.Adapter1", "Powered", "b", enabled ? "true" : "false"]
    action.running = true
  }

  function unblockFailed(message) {
    pendingAdapter = ""
    unblockTimer.stop()
    notice = message
  }

  function readSwitchResult(raw) {
    if (!pendingAdapter) return
    if (!adapter || adapter.dbusPath !== pendingAdapter) {
      unblockFailed("Bluetooth adapter is unavailable.")
      return
    }
    let rows = []
    try { rows = JSON.parse(raw).rfkilldevices || [] } catch (_) {}
    const radio = Array.isArray(rows) ? rows.find(row => row.type === "bluetooth" && row.device === adapter.adapterId) : null
    if (!radio) {
      unblockFailed("Bluetooth radio switch is unavailable.")
    } else if (radio.hard === "blocked") {
      unblockFailed("Bluetooth is blocked by a hardware switch.")
    } else if (radio.soft === "blocked" && radio.hard === "unblocked"
        && Number.isSafeInteger(radio.id) && radio.id >= 0) {
      unblockSwitch.command = ["/usr/bin/rfkill", "unblock", String(radio.id)]
      unblockSwitch.running = true
    } else if (radio.soft === "unblocked" && radio.hard === "unblocked") {
      waitForUnblock()
    } else {
      unblockFailed("Could not read the Bluetooth radio switch.")
    }
  }

  function waitForUnblock() {
    if (!pendingAdapter) return
    unblockTimer.start()
    completeUnblock()
  }

  function completeUnblock() {
    if (!unblockTimer.running) return
    if (!adapter || adapter.dbusPath !== pendingAdapter) {
      unblockFailed("Bluetooth adapter is unavailable.")
    } else if (!blocked && !changingPower) {
      unblockTimer.stop()
      pendingAdapter = ""
      if (!powered) setPowered(true)
    }
  }

  function toggleScan() {
    if (!scanButton.enabled) return
    pendingForget = ""
    if (scan.running) {
      endScan()
      return
    }
    notice = ""
    showNearby = true
    stoppingScan = false
    scan.running = true
  }

  function endScan() {
    stoppingScan = true
    scan.running = false
  }

  function changeDevice(path) {
    if (!powered || action.running) return
    const device = devices.find(item => item && item.dbusPath === path)
    if (!device || device.blocked) return
    pendingForget = ""
    const method = device.connected ? "Disconnect"
      : (device.paired || device.bonded || device.trusted) ? "Connect" : "Pair"
    notice = ""
    action.label = method.toLowerCase()
    action.path = path
    action.command = ["/usr/bin/busctl", "--system", "--timeout=45s", "call",
      "org.bluez", path, "org.bluez.Device1", method]
    action.running = true
  }

  function forgetDevice(path, clicked) {
    if (!powered || action.running || !rows.some(row => row.saved && row.path === path)) return
    notice = ""
    if (pendingForget !== path) {
      pendingForget = path
      // Start on Cancel when using the keyboard so holding Enter cannot remove the pair.
      if (!clicked) cursor = path
      return
    }

    pendingForget = ""
    action.label = "forget the device"
    action.path = path
    action.command = ["/usr/bin/busctl", "--system", "--timeout=15s", "call",
      "org.bluez", adapter.dbusPath, "org.bluez.Adapter1", "RemoveDevice", "o", path]
    action.running = true
  }

  onPoweredChanged: {
    if (!powered) {
      pendingForget = ""
      if (scan.running) endScan()
      showNearby = false
    }
  }
  onBlockedChanged: completeUnblock()
  onChangingPowerChanged: completeUnblock()
  onAdapterChanged: {
    pendingForget = ""
    completeUnblock()
  }

  // Query rfkill only on an explicit request. Match the BlueZ adapter to a
  // Bluetooth rfkill ID before clearing exactly that software block.
  Process {
    id: readSwitch
    command: ["/usr/bin/env", "LC_ALL=C", "/usr/bin/rfkill",
      "--json", "--output", "ID,TYPE,DEVICE,SOFT,HARD", "list", "bluetooth"]
    stdout: StdioCollector {
      id: switchOutput
      waitForEnd: true
    }
    onExited: function(code, status) {
      if (code === 0 && status === 0) root.readSwitchResult(switchOutput.text)
      else root.unblockFailed("Could not read the Bluetooth radio switch.")
    }
  }

  Process {
    id: unblockSwitch
    onExited: function(code, status) {
      if (code === 0 && status === 0) root.waitForUnblock()
      else root.unblockFailed("Could not clear the Bluetooth software block.")
    }
  }

  Timer {
    id: unblockTimer
    interval: 3000
    onTriggered: root.unblockFailed("Bluetooth is still blocked.")
  }

  Process {
    id: action
    property string label: ""
    property string path: ""
    stderr: StdioCollector {
      id: actionError
      waitForEnd: true
    }
    onExited: function(code, status) {
      if (status === 0 && code === 0) return
      if (action.label === "connect" && actionError.text.includes("br-connection-page-timeout")) {
        root.notice = "The device didn’t respond. Turn it on and disconnect it from other devices before retrying."
      } else {
        root.notice = "Could not " + action.label + "."
      }
    }
  }

  // BlueZ binds discovery to the caller's D-Bus connection. This process
  // owns its own scan and releases it on timeout, stop, or panel unload.
  Process {
    id: scan
    command: ["/usr/bin/bluetoothctl", "--timeout", "15", "scan", "on"]
    onExited: function(code, status) {
      if (!root.stoppingScan && (status !== 0 || code !== 0)) root.notice = "Could not scan for nearby devices."
      root.stoppingScan = false
    }
  }

  component Label: Text {
    color: Commons.Color.foreground
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    textFormat: Text.PlainText
    elide: Text.ElideRight
  }

  Column {
    id: content
    width: root.width
    spacing: Commons.Style.space(10)

    Row {
      id: header
      width: root.width
      spacing: Commons.Style.space(6)

      Label {
        width: Math.max(0, header.width - (powerButton.visible ? powerButton.width + header.spacing : 0))
        anchors.verticalCenter: parent.verticalCenter
        text: "Bluetooth"
        font.bold: true
        font.pixelSize: Commons.Style.font.subtitle
      }

      Button {
        id: powerButton
        visible: root.adapter !== null
        enabled: visible && !root.changingPower && !action.running && !root.pendingAdapter
        bordered: true
        selected: root.powered
        hasCursor: root.cursor === "power"
        text: root.powered ? "Turn off" : "Turn on"
        onClicked: {
          root.cursor = "power"
          root.changePower()
        }
      }
    }

    Label {
      width: root.width
      visible: text !== ""
      wrapMode: Text.WordWrap
      elide: Text.ElideNone
      color: root.notice || root.blocked ? Commons.Color.warning : Commons.Color.foreground
      opacity: root.notice || root.blocked ? 1 : 0.75
      text: root.notice || (root.forgetRow ? "Forget " + root.forgetRow.label + "? You’ll need to pair it again."
        : !root.adapter ? "No Bluetooth adapter found"
        : root.pendingAdapter ? "Unblocking Bluetooth…"
        : root.blocked ? "Bluetooth is blocked"
        : root.changingPower ? "Switching Bluetooth…"
        : action.running && !action.path ? "Updating Bluetooth…"
        : !root.powered ? "Bluetooth is off" : "")
    }

    Button {
      id: scanButton
      width: root.width
      visible: root.powered
      enabled: visible && !root.blocked && !root.changingPower && !action.running
      bordered: true
      hasCursor: root.cursor === "scan"
      text: scan.running ? "Stop scanning" : "Scan for devices"
      onClicked: {
        root.cursor = "scan"
        root.toggleScan()
      }
    }

    PanelSeparator { visible: root.powered && root.rows.length > 0 }

    ListView {
      id: deviceList
      visible: root.rows.length > 0
      width: root.width
      height: Math.min(contentHeight, Commons.Style.space(245))
      clip: true
      model: root.rows
      spacing: Commons.Style.space(3)
      boundsBehavior: Flickable.StopAtBounds

      delegate: Item {
        id: deviceRow
        required property var modelData
        readonly property bool updating: action.running && action.path === modelData.path
        readonly property bool confirming: modelData.saved && root.pendingForget === modelData.path
        width: deviceList.width
        height: Math.max(deviceLabel.implicitHeight, deviceActions.implicitHeight) + Commons.Style.space(5)

        Column {
          id: deviceLabel
          width: Math.max(0, deviceRow.width - deviceActions.width - Commons.Style.space(8))
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(2)
          Label {
            width: deviceLabel.width
            text: deviceRow.modelData.label
            font.bold: deviceRow.modelData.connected
          }
          Label {
            width: deviceLabel.width
            opacity: 0.7
            text: {
              const row = deviceRow.modelData
              if (row.blocked) return "Blocked"
              if (row.connected) return row.battery >= 0 ? "Connected · " + row.battery + "%" : "Connected"
              return row.known ? "Saved device" : "Nearby device"
            }
          }
        }

        Row {
          id: deviceActions
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(4)

          Button {
            width: Commons.Style.space(105)
            horizontalPadding: Commons.Style.space(4)
            verticalPadding: Commons.Style.space(5)
            enabled: !action.running && (deviceRow.confirming || !deviceRow.modelData.blocked)
            bordered: true
            hasCursor: root.cursor === deviceRow.modelData.path
            text: deviceRow.updating ? "Working…" : deviceRow.confirming ? "Cancel"
              : deviceRow.modelData.connected ? "Disconnect" : deviceRow.modelData.known ? "Connect" : "Pair"
            onClicked: {
              root.cursor = deviceRow.modelData.path
              root.activate()
            }
          }

          Button {
            visible: deviceRow.modelData.saved
            enabled: visible && !action.running
            bordered: true
            horizontalPadding: Commons.Style.space(6)
            verticalPadding: Commons.Style.space(5)
            hasCursor: root.cursor === deviceRow.modelData.path + "/forget"
            foreground: deviceRow.confirming ? Commons.Color.warning : Commons.Color.foreground
            text: deviceRow.confirming ? "Confirm" : "Forget"
            onClicked: {
              root.cursor = deviceRow.modelData.path + "/forget"
              root.activate(true)
            }
          }
        }
      }
    }

    Label {
      width: root.width
      visible: root.powered && root.rows.length === 0
      opacity: 0.75
      text: scan.running ? "Looking for nearby devices…" : root.showNearby ? "No nearby devices found" : "No saved devices"
    }
  }
}
