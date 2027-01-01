import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons as Commons
import qs.Ui
import "." as Local

Column {
  id: root
  spacing: Commons.Style.space(12)

  readonly property var battery: Local.Status.sample.battery || ({})
  readonly property string status: battery.status || "Unknown"
  readonly property var device: UPower.displayDevice
  readonly property int seconds: !device || !device.ready ? 0
    : status === "Discharging" ? device.timeToEmpty : status === "Charging" ? device.timeToFull : 0
  readonly property string service: "org.freedesktop.UPower.PowerProfiles"
  readonly property string path: "/org/freedesktop/UPower/PowerProfiles"
  readonly property var bus: ["/usr/bin/busctl", "--system", "--timeout=4s", "--json=short"]
  readonly property var modes: [
    { value: "power-saver", label: "Power Saver" },
    { value: "balanced", label: "Balanced" },
    { value: "performance", label: "Performance" }
  ]
  property var available: []
  property string current: ""
  property string pending: ""
  property string message: ""
  property string degraded: ""
  property int cursor: -1

  function move(delta) {
    if (!available.length) return
    const start = cursor < 0 ? available.findIndex(m => m.value === current) : cursor
    cursor = Math.max(0, Math.min(available.length - 1, start + delta))
  }

  function activate() {
    if (cursor >= 0 && cursor < available.length) choose(available[cursor].value)
  }

  function choose(value) {
    if (pending || value === current || !available.some(m => m.value === value)) return
    pending = value
    message = ""
    writeProfile.command = bus.concat(["set-property", service, path, service, "ActiveProfile", "s", value])
    writeProfile.running = true
  }

  function unavailable() {
    current = ""
    pending = ""
    cursor = -1
    available = []
    message = "Power modes unavailable"
  }

  function readResult(text) {
    if (writeProfile.running) return
    try {
      const props = JSON.parse(text).data[0]
      const supported = props.Profiles.data.map(p => p.Profile.data)
      const choices = modes.filter(m => supported.indexOf(m.value) !== -1)
      if (!choices.length || !supported.includes(props.ActiveProfile.data)) {
        unavailable()
        return
      }
      if (available.map(m => m.value).join() !== choices.map(m => m.value).join()) {
        available = choices
        cursor = -1
      }
      current = props.ActiveProfile.data
      degraded = props.PerformanceDegraded ? props.PerformanceDegraded.data : ""
      if (pending) {
        message = pending === current ? "" : "Power mode was not applied"
        pending = ""
      } else if (message === "Power modes unavailable") message = ""
    } catch (e) {
      unavailable()
    }
  }

  // This component exists only while the battery popup is open.
  Process {
    id: readProfiles
    command: root.bus.concat(["call", root.service, root.path, "org.freedesktop.DBus.Properties",
                              "GetAll", "s", root.service])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.readResult(text)
    }
    stderr: StdioCollector {}
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!writeProfile.running && !readProfiles.running) readProfiles.running = true
  }

  Process {
    id: writeProfile
    stderr: StdioCollector {}
    onExited: function(code) {
      if (code !== 0) {
        root.pending = ""
        root.message = "Could not switch power mode"
      }
      readProfiles.running = true
    }
  }

  component Label: Text {
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    color: Commons.Color.foreground
    textFormat: Text.PlainText
    elide: Text.ElideRight
  }

  component Reading: Item {
    id: reading
    required property string label
    required property string value
    width: parent.width
    implicitHeight: Math.max(caption.implicitHeight, result.implicitHeight)
    Label {
      id: caption
      text: reading.label
      opacity: 0.75
    }
    Label {
      id: result
      anchors.right: parent.right
      width: Math.max(0, parent.width - caption.width - Commons.Style.space(8))
      horizontalAlignment: Text.AlignRight
      text: reading.value
    }
  }

  Item {
    width: parent.width
    implicitHeight: Math.max(level.implicitHeight, source.implicitHeight)
    Label {
      id: level
      anchors.verticalCenter: parent.verticalCenter
      text: root.battery.level === undefined ? "—" : root.battery.level + "%"
      font.pixelSize: Commons.Style.font.displayLarge
      font.bold: true
    }
    Column {
      id: source
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      Label {
        anchors.right: parent.right
        text: root.battery.external ? "Plugged in" : "On battery"
        font.bold: true
      }
      Label {
        anchors.right: parent.right
        opacity: 0.75
        text: {
          if (root.seconds <= 0) return root.status
          const mins = Math.max(1, Math.round(root.seconds / 60))
          const duration = (mins >= 60 ? Math.floor(mins / 60) + "h " : "") + mins % 60 + "m"
          return duration + (root.status === "Charging" ? " until full" : " remaining")
        }
      }
    }
  }

  Rectangle {
    width: parent.width
    height: Commons.Style.space(5)
    radius: height / 2
    color: Qt.alpha(Commons.Color.foreground, 0.14)
    Rectangle {
      width: parent.width * (root.battery.level || 0) / 100
      height: parent.height
      radius: parent.radius
      color: root.battery.level <= 15 && !root.battery.external ? Commons.Color.warning : Commons.Color.accent
    }
  }

  Label {
    text: "Power mode"
    font.pixelSize: Commons.Style.font.subtitle
    font.bold: true
  }

  Row {
    id: buttons
    width: parent.width
    spacing: Commons.Style.space(6)
    visible: root.available.length > 0
    Repeater {
      model: root.available
      delegate: Button {
        required property int index
        required property var modelData
        width: Math.floor((buttons.width + buttons.spacing) / root.available.length) - buttons.spacing
        horizontalPadding: Commons.Style.space(4)
        verticalPadding: Commons.Style.space(7)
        text: modelData.label
        selected: modelData.value === root.current
        hasCursor: index === root.cursor
        bordered: true
        enabled: !root.pending
        onClicked: {
          root.cursor = -1
          root.choose(modelData.value)
        }
        Rectangle {
          anchors.bottom: parent.bottom
          anchors.horizontalCenter: parent.horizontalCenter
          visible: parent.selected
          width: parent.width * 0.6
          height: Commons.Style.space(2)
          color: Commons.Color.accent
        }
      }
    }
  }

  Label {
    width: parent.width
    visible: text.length > 0
    color: root.message || root.degraded ? Commons.Color.warning : Commons.Color.foreground
    text: root.message || (root.pending ? "Switching…" : !root.available.length ? "Reading power modes…"
      : root.degraded ? "Performance limited · " + root.degraded.replace(/-/g, " ") : "")
  }

  PanelSeparator {}
  Column {
    width: parent.width
    spacing: Commons.Style.space(7)
    Reading {
      visible: typeof root.battery.watts === "number"
      label: root.status === "Charging" ? "Charging rate" : root.status === "Discharging" ? "Battery draw" : "Battery flow"
      value: visible ? root.battery.watts.toFixed(1) + " W" : ""
    }
    Reading {
      visible: typeof root.battery.energy === "number"
      label: "Stored energy"
      value: visible ? root.battery.energy.toFixed(1)
        + (root.battery.full > 0 ? " / " + root.battery.full.toFixed(1) : "") + " Wh" : ""
    }
    Reading {
      visible: root.battery.volts > 0
      label: "Voltage"
      value: visible ? root.battery.volts.toFixed(2) + " V" : ""
    }
    Reading {
      visible: typeof root.battery.cycles === "number" && root.battery.cycles >= 0
      label: "Charge cycles"
      value: String(root.battery.cycles)
    }
    Reading {
      visible: !!root.battery.chargeMode
      label: "Charging mode"
      value: root.battery.chargeMode || ""
    }
  }
}
