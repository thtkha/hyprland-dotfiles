import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "thtkha.audio"

  readonly property var sink: Quickshell.env("PIPEWIRE_RUNTIME_DIR") ? Pipewire.defaultAudioSink : null
  readonly property var output: sink && sink.ready ? sink.audio : null
  readonly property string deviceName: sink ? (sink.description || sink.name) : ""
  readonly property int volumePercent: output ? Math.round(output.volume * 100) : 0
  readonly property bool muted: output ? output.muted : false
  property real wheelRemainder: 0
  onSinkChanged: wheelRemainder = 0

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Follow the current output without tracking input devices or app streams.
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }

  function outputIcon() {
    // Same speaker glyphs as the source laptop's audio widget.
    if (!output || muted || volumePercent === 0) return ""
    if (volumePercent >= 67) return ""
    if (volumePercent >= 34) return ""
    return ""
  }

  function adjustVolume(delta) {
    if (!output) return
    const wheel = Util.wheelSteps(wheelRemainder, delta)
    wheelRemainder = wheel.remainder
    if (wheel.steps === 0) return
    const next = Math.max(0, Math.min(Math.max(100, volumePercent), volumePercent + wheel.steps * 5))
    if (next !== volumePercent) output.volume = next / 100
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? root.barSize : contents.implicitWidth + Style.space(14)
    fixedHeight: root.vertical ? Style.bar.iconSlot : root.barSize
    dimmed: !root.output
    pressable: !!root.output
    pressFeedbackButtons: root.output ? Qt.RightButton : Qt.NoButton
    tooltipText: root.output
      ? root.deviceName + "\n" + (root.muted ? "Muted · " : "") + root.volumePercent + "%"
        + "\nScroll to adjust · Right-click to mute or unmute"
      : "Audio output unavailable"

    onPressed: function(button) {
      if (button === Qt.RightButton && root.output) root.output.muted = !root.muted
    }

    onWheelMoved: delta => root.adjustVolume(delta)

    Row {
      id: contents
      anchors.centerIn: parent
      spacing: Style.space(4)
      scale: button.pressScale

      OpticalGlyph {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.bar.iconCanvas
        height: Style.bar.iconCanvas
        text: root.outputIcon()
        fontFamily: "JetBrainsMono Nerd Font"
        paintedSize: Style.bar.iconSize
        color: button.foreground
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.vertical
        text: root.output ? root.volumePercent + "%" : "—"
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.body
        renderType: Text.NativeRendering
      }
    }
  }
}
