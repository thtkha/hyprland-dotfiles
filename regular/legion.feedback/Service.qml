import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Commons as Commons
import qs.plugins.osd as Feedback

Item {
  id: root
  property var shell: null
  property bool initialized: false
  Component.onCompleted: initialized = true

  // One non-interactive surface, even when the bar appears on several outputs.
  Feedback.Osd { id: osd }

  readonly property bool audioAvailable: !!Quickshell.env("PIPEWIRE_RUNTIME_DIR")
  readonly property var sink: audioAvailable ? Pipewire.defaultAudioSink : null
  readonly property var source: audioAvailable ? Pipewire.defaultAudioSource : null
  readonly property var output: sink && sink.ready ? sink.audio : null
  readonly property var mic: source && source.ready ? source.audio : null
  PwObjectTracker { objects: [root.sink, root.source].filter(node => !!node) }

  // Listen to the current devices, without announcing initial values or mic gain.
  Connections {
    target: root.output
    function onVolumeChanged() { Qt.callLater(root.showVolume) }
    function onMutedChanged() { Qt.callLater(root.showVolume) }
  }
  function showVolume() {
    if (!output) return
    const level = Math.round(output.volume * 100)
    const icon = level === 0 ? "󰖁" : level < 34 ? "󰕿" : level < 67 ? "󰖀" : "󰕾"
    osd.show(output.muted ? "volume-muted" : icon, "", String(level), "100",
             (output.muted ? "Muted · " : "") + level + "%", "1200")
  }
  Connections {
    target: root.mic
    function onMutedChanged() {
      const muted = root.mic.muted
      osd.show(muted ? "mic-muted" : "mic", muted ? "Mic muted" : "Mic on", "", "", "", "1200")
    }
  }

  readonly property string panel: Quickshell.env("LEGION_PANEL_BACKLIGHT") || ""
  readonly property string keyboard: "/sys/class/leds/platform::kbd_backlight"
  Commons.WatchedFile {
    id: screenMax
    path: root.panel ? root.panel + "/max_brightness" : ""
  }
  Commons.WatchedFile {
    path: root.panel ? root.panel + "/brightness" : ""
    onTextChanged: {
      if (!root.initialized || !text.trim() || !(Number(screenMax.text) > 0)) return
      const percent = Math.round(100 * Number(text) / Number(screenMax.text))
      osd.show("󰃠", "", String(percent), "100", "", "1200")
    }
  }
  Commons.WatchedFile {
    id: keyboardMax
    path: root.keyboard + "/max_brightness"
  }
  Commons.WatchedFile {
    id: keyboardLevel
    path: root.keyboard + "/brightness"
    onTextChanged: {
      if (!root.initialized || !text.trim() || !(Number(keyboardMax.text) > 0)) return
      const max = Number(keyboardMax.text)
      const level = Number(text)
      const label = max === 2 ? ["Off", "Low", "High"][level] : level + "/" + max
      osd.show("keyboard", "", String(level), String(max), label, "1200")
    }
  }
  // Fn+Space is handled by firmware. Its notification is on a separate file.
  FileView {
    path: root.keyboard + "/brightness_hw_changed"
    watchChanges: true
    preload: false
    printErrors: false
    onFileChanged: keyboardLevel.reread()
  }
  Commons.WatchedFile {
    path: "/sys/firmware/acpi/platform_profile"
    onTextChanged: {
      const profile = text.trim()
      if (!root.initialized || !profile) return
      const labels = { "low-power": "Power Saver", "balanced": "Balanced",
                       "performance": "Performance", "max-power": "Max Power", "custom": "Custom" }
      osd.show("󰓅", labels[profile] || profile, "", "", "", "1400")
    }
  }
}
