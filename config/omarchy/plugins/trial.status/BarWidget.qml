import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui
import "." as Local

BarWidget {
  id: root
  moduleName: "trial.status"

  readonly property var sample: Local.Status.sample
  readonly property bool links: root.settings.group !== "system"
  readonly property bool system: root.settings.group !== "links"
  readonly property var network: sample.network || null
  readonly property var battery: sample.battery || null
  readonly property string bluetooth: sample.bluetooth || ""
  readonly property string unready: "Reading system status…"
  property Item activeAnchor: null

  implicitWidth: icons.implicitWidth
  implicitHeight: icons.implicitHeight

  function close() {
    activeAnchor = null
  }

  function closeForPopoutSwitch() {
    close()
  }

  function toggleDetails(anchor) {
    if (activeAnchor === anchor) close()
    else activeAnchor = anchor
  }

  function percentage(value) {
    return typeof value === "number" ? value + "%" : "Unavailable"
  }

  readonly property string networkLabel: {
    if (!network) return unready
    if (!network.name) return "No active Ethernet or Wi-Fi link"
    var name = network.kind === "wifi" ? "Wi-Fi" : "Ethernet"
    return name + " · " + network.name + (network.defaultRoute ? "" : " · no default route")
  }

  readonly property string batteryLabel: {
    if (!battery) return "No battery reading"
    var level = percentage(battery.level)
    if (battery.status && battery.status !== "Unknown") level += " · " + battery.status
    if (battery.external) level += " · plugged in"
    return level
  }

  function batteryGlyph() {
    if (!battery) return ""
    const levels = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    const charging = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
    const index = Math.max(0, Math.min(9, Math.floor((battery.level - 1) / 10)))
    return (battery.status === "Charging" ? charging : levels)[index]
  }

  component StatusIcon: BarIconButton {
    id: slot
    bar: root.bar
    onPressed: function(button) {
      if (button === Qt.LeftButton) root.toggleDetails(slot)
    }
  }

  Grid {
    id: icons
    columns: root.vertical ? 1 : 4

    StatusIcon {
      visible: root.links && !!root.bluetooth
      text: root.bluetooth ? (root.bluetooth === "Blocked" ? "󰂲" : "󰂯") : ""
      tooltipText: "Bluetooth · " + root.bluetooth
      dimmed: root.bluetooth === "Blocked"
    }

    StatusIcon {
      visible: root.links
      text: !root.network || !root.network.name ? "󰤭" : (root.network.kind === "wifi" ? "󰤨" : "󰈀")
      dimmed: !root.network || !root.network.defaultRoute
      tooltipText: root.networkLabel
    }

    StatusIcon {
      id: displayIcon
      visible: root.system
      text: "󰍹"
      tooltipText: "Displays · CPU " + root.percentage(root.sample.cpu)
    }

    StatusIcon {
      visible: root.system && !!root.battery
      text: root.batteryGlyph()
      labelText: root.battery && !root.vertical ? root.percentage(root.battery.level) : ""
      tooltipText: root.batteryLabel
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.activeAnchor || displayIcon
    owner: root
    bar: root.bar
    open: !!root.activeAnchor
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Commons.Style.space(376))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      implicitHeight: details.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        if (root.bar) root.bar.switchPanelFrom(root, direction)
      }

      Column {
        id: details
        width: parent.width
        spacing: Commons.Style.space(8)

        Text {
          text: "System status"
          color: Commons.Color.foreground
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.title
          font.bold: true
        }

        InfoLine { label: "Network"; value: root.networkLabel }

        InfoLine {
          visible: !!root.bluetooth
          label: "Bluetooth"
          value: root.bluetooth
        }

        Repeater {
          model: Quickshell.screens
          delegate: InfoLine {
            required property var modelData
            label: modelData.name
            value: modelData.width + " × " + modelData.height
          }
        }

        InfoLine {
          visible: typeof root.sample.brightness === "number"
          label: "Backlight"
          value: root.percentage(root.sample.brightness)
        }

        InfoLine {
          visible: !!root.battery
          label: "Battery"
          value: root.batteryLabel
        }

        InfoLine { label: "CPU"; value: root.percentage(root.sample.cpu) }
        InfoLine { label: "Memory"; value: root.percentage(root.sample.memory) }
      }
    }
  }

  component InfoLine: Row {
    id: line
    required property string label
    required property string value

    width: parent.width
    spacing: Commons.Style.space(12)
    Text {
      id: caption
      width: Commons.Style.space(94)
      text: line.label
      color: Commons.Color.foreground
      opacity: 0.8
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.body
      textFormat: Text.PlainText
      elide: Text.ElideRight
    }
    Text {
      width: Math.max(0, line.width - caption.width - line.spacing)
      text: line.value
      color: Commons.Color.foreground
      font: caption.font
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
    }
  }
}
