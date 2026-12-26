import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Ui
import qs.Commons
import Quickshell.Services.Mpris
import "MediaModel.js" as MediaModel

BarWidget {
  id: root
  moduleName: "omarchy.media"

  // A cloned bar intentionally exposes no shell services to its widgets.
  // Read MPRIS directly so this control stays functional under the local bar.
  readonly property var players: Mpris.players ? Mpris.players.values : []
  // The last app that began playback owns the controls until another app
  // begins playback. Pausing is deliberately not a source switch.
  property string selectedPlayerKey: ""

  function playerKey(player) {
    return String(player && (player.dbusName || player.desktopEntry || player.identity) || "")
  }

  // MPRIS identifies the player, while Hyprland identifies its window class.
  // Keep this mapping fixed rather than inserting player-provided strings into
  // a shell command.
  function windowSelectorFor(player) {
    var dbusName = String(player && player.dbusName || "").toLowerCase()
    var desktopEntry = String(player && player.desktopEntry || "").toLowerCase()
    var identity = String(player && player.identity || "").toLowerCase()

    if (dbusName.indexOf("cider") !== -1 || desktopEntry === "cider" || identity === "cider")
      return "class:^(cider)$"
    if (dbusName.indexOf("chromium") !== -1 || desktopEntry === "google-chrome"
        || desktopEntry === "chromium" || desktopEntry === "chromium-browser")
      return "class:^(google-chrome|chromium|chromium-browser)$"
    return ""
  }

  function focusActivePlayer() {
    var selector = root.windowSelectorFor(root.activePlayer)
    if (!selector || !root.bar) return false
    // Focusing a window also follows it onto the workspace where it lives.
    Hyprland.dispatch("hl.dsp.focus({ window = hl.get_window(" + JSON.stringify(selector) + ") })")
    return true
  }

  function ensureSelectedPlayer() {
    var selectedExists = false
    for (var i = 0; i < players.length; i++) {
      if (playerKey(players[i]) === selectedPlayerKey) selectedExists = true
    }
    if (!selectedExists) selectedPlayerKey = ""
    if (selectedPlayerKey) return

    for (var j = 0; j < players.length; j++) {
      var player = players[j]
      if (player && !MediaModel.isProxyPlayer(player) && player.isPlaying) {
        selectedPlayerKey = playerKey(player)
        return
      }
    }
  }

  readonly property var activePlayer: {
    var cider = null
    var selected = null
    var playing = null
    var track = null
    var controllable = null
    for (var i = 0; i < players.length; i++) {
      var player = players[i]
      if (!player || MediaModel.isProxyPlayer(player)) continue
      var dbusName = String(player.dbusName || "").toLowerCase()
      var desktopEntry = String(player.desktopEntry || "").toLowerCase()
      var identity = String(player.identity || "").toLowerCase()
      if (!cider && (dbusName === "org.mpris.mediaplayer2.cider"
          || desktopEntry === "cider" || identity === "cider")) cider = player
      if (!selected && playerKey(player) === selectedPlayerKey) selected = player
      if (!playing && player.isPlaying) playing = player
      if (!track && MediaModel.hasTrackMetadata(player)) track = player
      if (!controllable && MediaModel.playerCanControl(player)) controllable = player
    }
    // A playing source wins immediately; once it pauses, the selected source
    // stays in place. Cider remains the sensible default after a shell reload.
    return (selected && selected.isPlaying ? selected : null)
      || playing || selected || cider || track || controllable || null
  }

  Instantiator {
    model: root.players
    delegate: Connections {
      required property var modelData
      target: modelData
      function onIsPlayingChanged() {
        if (modelData.isPlaying) root.selectedPlayerKey = root.playerKey(modelData)
      }
    }
  }

  Component.onCompleted: Qt.callLater(ensureSelectedPlayer)
  onPlayersChanged: ensureSelectedPlayer()
  readonly property bool hasMedia: activePlayer !== null && (activePlayer.trackTitle || activePlayer.trackArtist)
  readonly property string playIcon: activePlayer && activePlayer.isPlaying ? "󰏤" : "󰐊"
  readonly property string title: hasMedia ? (activePlayer.trackTitle || activePlayer.identity || "Media") : "No media"
  readonly property string artist: hasMedia && activePlayer.trackArtist ? activePlayer.trackArtist : ""

  property int titleWidth: 210

  function close() {}

  function runAction(action) {
    var player = activePlayer
    if (!player) return false

    if (action === "previous" && player.canGoPrevious) {
      player.previous()
      return true
    }
    if (action === "next" && player.canGoNext) {
      player.next()
      return true
    }
    if (action === "playPause") {
      if (player.isPlaying && player.canPause) player.pause()
      else if (!player.isPlaying && player.canPlay) player.play()
      else if (player.canTogglePlaying) player.togglePlaying()
      else return false
      return true
    }
    return false
  }

  visible: true
  implicitWidth: row.implicitWidth + Style.space(16)
  implicitHeight: barSize

  component TransportControl: Item {
    required property string icon
    required property bool available
    required property string action

    implicitWidth: Style.space(24)
    implicitHeight: root.barSize
    opacity: available ? 1.0 : 0.35

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: parent.icon
      color: root.bar.barForeground
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.body
    }

    MouseArea {
      anchors.fill: parent
      enabled: parent.available
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.runAction(parent.action)
    }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(2)

    TransportControl {
      icon: "󰒮"
      available: root.activePlayer && root.activePlayer.canGoPrevious
      action: "previous"
    }

    TransportControl {
      icon: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
      available: root.activePlayer && (root.activePlayer.canTogglePlaying || root.activePlayer.canPlay || root.activePlayer.canPause)
      action: "playPause"
    }

    TransportControl {
      icon: "󰒭"
      available: root.activePlayer && root.activePlayer.canGoNext
      action: "next"
    }

    Item {
      id: scrollClip
      width: root.titleWidth
      height: root.barSize
      clip: true

      Item {
        id: marqueeContent
        height: parent.height
        readonly property real loopWidth: labelText.implicitWidth + loopSeparator.implicitWidth

        Text {
          id: labelText
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.title + (root.artist ? "  ·  " + root.artist : "")
          color: root.hasMedia ? root.bar.barForeground : Qt.darker(root.bar.barForeground, 1.5)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body

          readonly property bool needsScroll: implicitWidth > scrollClip.width

          onTextChanged: {
            scrollAnim.stop()
            marqueeContent.x = 0
            if (needsScroll) scrollAnim.start()
          }

          Component.onCompleted: if (needsScroll) scrollAnim.start()
        }

        Text {
          id: loopSeparator
          anchors.verticalCenter: parent.verticalCenter
          x: labelText.implicitWidth
          visible: labelText.needsScroll
          textFormat: Text.PlainText
          text: "  ·  "
          color: labelText.color
          font: labelText.font
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          x: marqueeContent.loopWidth
          visible: labelText.needsScroll
          textFormat: Text.PlainText
          text: labelText.text
          color: labelText.color
          font: labelText.font
        }
      }

      NumberAnimation {
        id: scrollAnim
        target: marqueeContent
        property: "x"
        loops: Animation.Infinite
        duration: Math.max(8000, marqueeContent.loopWidth * 50)
        from: 0
        to: -marqueeContent.loopWidth
        easing.type: Easing.Linear
      }

      MouseArea {
        anchors.fill: parent
        enabled: root.activePlayer !== null && root.windowSelectorFor(root.activePlayer) !== ""
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.focusActivePlayer()
      }
    }
  }

  HoverHandler {
    onHoveredChanged: {
      if (!root.bar) return
      if (hovered) root.bar.showTooltip(root, root.hasMedia ? (root.title + (root.artist ? " — " + root.artist : "")) : "No media player detected")
      else root.bar.hideTooltip(root)
    }
  }
}
