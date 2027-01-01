pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons as Commons
import qs.Ui

Flickable {
  id: root

  required property bool opened
  required property QtObject bar
  required property var outputNode
  readonly property bool ready: opened && !!Quickshell.env("PIPEWIRE_RUNTIME_DIR") && Pipewire.ready
  readonly property var inputNode: ready ? Pipewire.defaultAudioSource : null
  readonly property var nodes: ready && Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var output: ready && outputNode && outputNode.ready ? outputNode.audio : null
  readonly property var input: inputNode && inputNode.ready ? inputNode.audio : null
  property var outputs: []
  property var inputs: []
  property string cursor: ""
  property var pending: null
  property string message: ""

  implicitHeight: body.implicitHeight
  contentWidth: width
  contentHeight: body.implicitHeight
  boundsBehavior: Flickable.StopAtBounds
  flickableDirection: Flickable.VerticalFlick
  clip: true

  Controls.ScrollBar.vertical: Controls.ScrollBar {
    policy: Controls.ScrollBar.AsNeeded
  }

  PwObjectTracker { objects: root.inputNode ? [root.inputNode] : [] }

  onOpenedChanged: {
    if (opened) {
      cursor = ""
      contentY = 0
      refreshTimer.restart()
    } else {
      outputs = []
      inputs = []
      pending = null
      message = ""
      refreshTimer.stop()
      selectionTimeout.stop()
    }
  }

  onNodesChanged: if (opened) refreshTimer.restart()
  onOutputNodeChanged: updateSelection()
  onInputNodeChanged: updateSelection()

  Timer {
    id: refreshTimer
    interval: 35
    onTriggered: root.refreshDevices()
  }

  Timer {
    id: selectionTimeout
    interval: 2500
    onTriggered: {
      root.updateSelection()
      if (root.pending) {
        root.message = root.pending.sink ? "Could not switch audio output" : "Could not switch audio input"
        root.pending = null
      }
    }
  }

  function refreshDevices() {
    if (!opened) return
    const sinks = []
    const sources = []
    for (const node of nodes) {
      // The Legion smart filter belongs to the hardware speaker route.
      // Leave it out of the list of outputs a user can select.
      if (!node || node.isStream || !node.audio || node.name === "legion.speakers.in") continue
      const row = {
        id: node.id, name: node.name, sink: node.isSink,
        key: (node.isSink ? "output:" : "input:") + node.id + ":" + node.name,
        label: node.nickname || node.description || node.name
      }
      if (node.isSink) sinks.push(row)
      else sources.push(row)
    }
    const byName = (a, b) => a.label.localeCompare(b.label) || a.id - b.id
    sinks.sort(byName)
    sources.sort(byName)
    // Audio nodes can disappear while PipeWire emits change signals. Keep
    // delegates on plain snapshots and resolve a live node only on a click.
    if (JSON.stringify(sinks) !== JSON.stringify(outputs)) outputs = sinks
    if (JSON.stringify(sources) !== JSON.stringify(inputs)) inputs = sources
  }

  function matches(node, row) {
    return !!node && node.id === row.id && node.name === row.name
  }

  function isSelected(row) {
    return matches(row.sink ? outputNode : inputNode, row)
  }

  function selectDevice(row) {
    if (!ready || isSelected(row) || (pending && pending.key === row.key)) return
    const device = nodes.find(node => matches(node, row))
    if (!device || !device.audio) {
      message = "That audio device is no longer available"
      return
    }
    pending = row
    message = ""
    selectionTimeout.restart()
    if (row.sink) Pipewire.preferredDefaultAudioSink = device
    else Pipewire.preferredDefaultAudioSource = device
    updateSelection()
  }

  function updateSelection() {
    if (pending && isSelected(pending)) {
      pending = null
      selectionTimeout.stop()
    }
  }

  function setVolume(channel, value) {
    if (channel) {
      const target = Math.round(Math.max(0, Math.min(1, value)) * 100) / 100
      if (Math.round(channel.volume * 100) !== Math.round(target * 100)) channel.volume = target
    }
  }

  function toggleMute(channel) {
    if (channel) channel.muted = !channel.muted
  }

  function move(dx, dy) {
    const keys = []
    if (output) keys.push("output")
    for (const row of outputs) keys.push(row.key)
    if (input) keys.push("input")
    for (const row of inputs) keys.push(row.key)
    if (!keys.length) return
    const index = keys.indexOf(cursor)
    if (dy !== 0 || index < 0) {
      cursor = keys[index < 0 ? 0 : Math.max(0, Math.min(keys.length - 1, index + dy))]
    }
    if (dx !== 0) {
      const channel = cursor === "output" ? output : cursor === "input" ? input : null
      if (channel) setVolume(channel, channel.volume + dx * 0.05)
    }
  }

  function activate() {
    if (cursor === "output") toggleMute(output)
    else if (cursor === "input") toggleMute(input)
    else {
      const row = outputs.concat(inputs).find(device => device.key === cursor)
      if (row) selectDevice(row)
    }
  }

  function showCursor(item) {
    const point = item.mapToItem(body, 0, 0)
    if (point.y < contentY) contentY = point.y
    else if (point.y + item.height > contentY + height) contentY = point.y + item.height - height
  }

  component Label: Text {
    color: Commons.Color.foreground
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    textFormat: Text.PlainText
    elide: Text.ElideRight
  }

  component LevelRow: CursorSurface {
    id: level
    required property string key
    required property var channel
    width: parent.width
    implicitHeight: Math.max(mute.implicitHeight, slider.implicitHeight)
    hasCursor: root.cursor === level.key
    onHasCursorChanged: if (hasCursor) root.showCursor(level)

    PanelSlider {
      id: slider
      bar: root.bar
      anchors.left: parent.left
      anchors.right: percent.left
      anchors.rightMargin: Commons.Style.space(5)
      anchors.verticalCenter: parent.verticalCenter
      value: level.channel ? level.channel.volume : 0
      opacity: level.channel && level.channel.muted ? 0.45 : 1
      enabled: !!level.channel
      onMoved: function(value) {
        root.cursor = level.key
        root.setVolume(level.channel, value)
      }
      onRightClicked: root.toggleMute(level.channel)
    }

    Label {
      id: percent
      anchors.right: mute.left
      anchors.rightMargin: Commons.Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      width: Commons.Style.space(43)
      horizontalAlignment: Text.AlignRight
      text: Math.round(slider.liveValue * 100) + "%"
    }

    Button {
      id: mute
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Commons.Style.space(83)
      verticalPadding: Commons.Style.space(5)
      horizontalPadding: Commons.Style.space(6)
      text: level.channel && level.channel.muted ? "Unmute" : "Mute"
      enabled: !!level.channel
      bordered: true
      selected: !!level.channel && level.channel.muted
      onClicked: {
        root.cursor = level.key
        root.toggleMute(level.channel)
      }
    }
  }

  component DeviceRow: Button {
    id: device
    required property var modelData
    width: parent.width
    leftAlign: true
    verticalPadding: Commons.Style.space(5)
    text: device.modelData.label + (root.pending && root.pending.key === device.modelData.key ? " …" : "")
    tooltipText: device.modelData.label
    iconText: device.selected ? "✓" : " "
    selected: root.isSelected(device.modelData)
    hasCursor: root.cursor === device.modelData.key
    onHasCursorChanged: if (hasCursor) root.showCursor(device)
    onClicked: {
      root.cursor = device.modelData.key
      root.selectDevice(device.modelData)
    }
  }

  Column {
    id: body
    width: Math.max(0, root.width - (root.contentHeight > root.height ? Commons.Style.space(10) : 0))
    spacing: Commons.Style.space(7)

    Label {
      width: parent.width
      text: "Audio"
      font.bold: true
      font.pixelSize: Commons.Style.font.title
    }
    Label {
      width: parent.width
      visible: !root.ready
      text: "Audio service unavailable"
    }
    Label {
      visible: root.ready
      text: "Output"
      font.bold: true
    }
    LevelRow {
      visible: root.ready && !!root.output
      key: "output"
      channel: root.output
    }
    Repeater {
      model: root.outputs
      delegate: DeviceRow {}
    }
    Label {
      width: parent.width
      visible: root.ready && !root.outputs.length
      text: "No output devices"
      opacity: 0.75
    }
    PanelSeparator { visible: root.ready }
    Label {
      visible: root.ready
      text: "Input"
      font.bold: true
    }
    LevelRow {
      visible: root.ready && !!root.input
      key: "input"
      channel: root.input
    }
    Repeater {
      model: root.inputs
      delegate: DeviceRow {}
    }
    Label {
      width: parent.width
      visible: root.ready && !root.inputs.length
      text: "No input devices"
      opacity: 0.75
    }
    Label {
      width: parent.width
      visible: text.length > 0
      text: root.message
      color: Commons.Color.warning
    }
  }
}
