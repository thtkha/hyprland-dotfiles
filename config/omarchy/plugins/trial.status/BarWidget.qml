import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui
import "." as Local

BarWidget {
  id: root
  moduleName: "trial.status"

  readonly property var sample: Local.Status.sample
  readonly property bool links: !root.settings.group || root.settings.group === "links"
  readonly property bool system: !root.settings.group || root.settings.group === "system"
  readonly property var network: sample.network || null
  readonly property var battery: sample.battery || null
  readonly property var linkControls: regularLogin && links ? Local.LinkControls : null
  readonly property string bluetooth: linkControls ? linkControls.bluetooth : (sample.bluetooth || "")
  readonly property string currentPage: !panel.open ? "closed"
    : panel.loadedContent ? panel.loadedContent.currentPage : "loading"
  readonly property string unready: "Reading system status…"
  readonly property bool regularLogin: root.moduleName === "legion.status"
  readonly property var night: regularLogin && root.settings.group === "nightlight" ? Local.NightLight : null

  implicitWidth: icons.implicitWidth
  implicitHeight: icons.implicitHeight

  function close() {
    panel.open = false
  }

  function closeForPopoutSwitch() {
    close()
  }

  function showPage(anchor, page) {
    panel.anchorItem = anchor
    panel.page = page
    panel.open = true
    if (panel.loadedContent) panel.loadedContent.forceActiveFocus()
  }

  function togglePage(anchor, page) {
    if (panel.open && panel.anchorItem === anchor && panel.page === page) close()
    else showPage(anchor, page)
  }

  Connections {
    target: root.linkControls
    function onRequested(page, monitor) {
      const window = root.QsWindow.window
      if (!window || !window.screen || (monitor && window.screen.name !== monitor)) return
      root.showPage(page === "wifi" ? wifiIcon : bluetoothIcon, page)
    }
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
    property string page: ""
    bar: root.bar
    onPressed: function(button) {
      if (root.regularLogin && slot === displayIcon && button === Qt.LeftButton) {
        // Take focus from any open panel, then release it to the settings app.
        if (slot.bar && slot.bar.activePopout) {
          slot.bar.requestPopout(slot)
          slot.bar.releasePopout(slot)
        }
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/legion-action", "displays"])
      } else if (button === Qt.LeftButton) {
        root.togglePage(slot, root.regularLogin ? slot.page : "")
      } else if (button === Qt.RightButton && (slot === displayIcon || root.linkControls)) {
        root.togglePage(slot, "")
      }
    }
  }

  Grid {
    id: icons
    columns: root.vertical ? 1 : 5

    StatusIcon {
      id: bluetoothIcon
      page: "bluetooth"
      visible: root.links && !!root.bluetooth
      text: root.bluetooth ? (root.bluetooth === "Blocked" ? "󰂲" : "󰂯") : ""
      tooltipText: "Bluetooth · " + root.bluetooth
        + (root.regularLogin ? "\nClick for devices\nRight-click for system status" : "")
      dimmed: root.bluetooth === "Blocked" || root.bluetooth === "Off" || root.bluetooth === "Unavailable"
    }

    StatusIcon {
      id: wifiIcon
      page: "wifi"
      visible: root.links
      text: !root.network || !root.network.name ? "󰤭" : (root.network.kind === "wifi" ? "󰤨" : "󰈀")
      dimmed: !root.network || !root.network.defaultRoute
      tooltipText: root.networkLabel + (root.regularLogin ? "\nClick for Wi-Fi networks\nRight-click for system status" : "")
    }

    BarIconButton {
      bar: root.bar
      visible: !!root.night
      text: active ? "󰽥" : "󰖔"
      active: !!root.night && root.night.active
      activeColor: "#ffc46b"
      dimmed: !active
      property real remainder: 0
      tooltipText: !root.night ? "" : "Night Light · " + (active ? "On" : "Off") + " · " + root.night.kelvin + " K"
        + "\nClick or Super+N to toggle\nScroll up for warmer, down for cooler\nRight-click to reset to 4000 K"
      onPressed: function(button) {
        if (button === Qt.LeftButton) root.night.toggle()
        else if (button === Qt.RightButton) root.night.adjust(0)
      }
      onWheelMoved: function(delta) {
        const wheel = Commons.Util.wheelSteps(remainder, delta)
        remainder = wheel.remainder
        if (wheel.steps) root.night.adjust(wheel.steps)
      }
    }

    StatusIcon {
      id: displayIcon
      visible: root.system
      text: "󰍹"
      tooltipText: root.regularLogin ? "Display settings · Super+P\nRight-click for system status"
                                     : "Displays · CPU " + root.percentage(root.sample.cpu)
    }

    StatusIcon {
      page: "power"
      visible: root.system && !!root.battery
      text: root.batteryGlyph()
      labelText: root.battery && !root.vertical ? root.percentage(root.battery.level) : ""
      tooltipText: root.batteryLabel + (root.regularLogin ? "\nClick for power modes" : "")
    }
  }

  KeyboardPanel {
    id: panel
    property string page: ""
    onOpenChanged: {
      if (!root.linkControls) return
      if (!open && loadedContent && loadedContent.blocked) loadedContent.clearPrompt()
      if (open) root.linkControls.owner = root
      else if (root.linkControls.owner === root) root.linkControls.owner = null
    }
    anchorItem: displayIcon
    owner: root
    bar: root.bar
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Commons.Style.space(376))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keys
      readonly property string currentPage: !panel.page ? "status" : controls.item ? panel.page
        : controls.status === Loader.Error ? "error" : "loading"
      implicitHeight: !panel.page ? details.implicitHeight : controls.item ? controls.item.implicitHeight : failure.implicitHeight
      blocked: panel.page === "wifi" && !!controls.item && controls.item.editing
      function clearPrompt() { if (blocked) controls.item.cancelPrompt() }
      onBlockedChanged: if (!blocked && panel.open) keys.forceActiveFocus()
      onMoveRequested: function(dx, dy) { if (controls.item) controls.item.move(dx || dy) }
      onActivateRequested: { if (controls.item) controls.item.activate() }
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        if (root.bar) root.bar.switchPanelFrom(root, direction)
      }

      // Each panel owns its own device watches and releases them on close.
      Loader {
        id: controls
        width: parent.width
        active: root.regularLogin && panel.visible && panel.page !== ""
        source: !active ? "" : panel.page === "wifi" ? "WifiPanel.qml"
          : panel.page === "bluetooth" ? "BluetoothPanel.qml" : "PowerPanel.qml"
        onLoaded: keys.forceActiveFocus()
      }

      Text {
        id: failure
        visible: controls.status === Loader.Error
        text: "Could not load controls"
        color: Commons.Color.warning
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.body
      }

      Column {
        id: details
        visible: !panel.page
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
