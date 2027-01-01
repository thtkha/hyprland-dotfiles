pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Networking
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  implicitHeight: body.implicitHeight

  readonly property bool available: Networking.backend === NetworkBackendType.NetworkManager
  readonly property var devices: Networking.devices.values
  readonly property var wifi: devices.find(d => d && d.type === DeviceType.Wifi && d.connected)
    || devices.find(d => d && d.type === DeviceType.Wifi) || null
  readonly property bool wired: devices.some(d => d && d.type === DeviceType.Wired && d.connected)
  readonly property bool powered: !!wifi && Networking.wifiHardwareEnabled && Networking.wifiEnabled
  readonly property bool hotspot: !!wifi && wifi.mode === WifiDeviceMode.AccessPoint
  readonly property bool canScan: powered && !hotspot && wifi.nmManaged
  readonly property var scanTarget: canScan ? wifi : null
  property var scanner: null
  readonly property var networks: canScan && wifi.networks ? wifi.networks.values : []
  readonly property var rows: {
    const result = []
    // Keep only values in delegates. NetworkManager can withdraw an AP during a scan.
    for (const n of networks) {
      if (!n || !n.name || (!n.connected && !n.stateChanging && n.signalStrength <= 0)) continue
      result.push({ name: n.name, connected: n.connected, known: n.known,
        changing: n.stateChanging, strength: Math.round(n.signalStrength * 100), security: n.security })
    }
    return result.sort((a, b) => Number(b.connected) - Number(a.connected)
      || Number(b.known) - Number(a.known) || b.strength - a.strength || a.name.localeCompare(b.name))
  }

  property string cursor: ""
  property string promptName: ""
  readonly property bool editing: promptName !== ""
  property string notice: ""
  property string pending: ""
  property bool connecting: false
  property int radioTarget: -1
  readonly property bool busy: pending !== "" || radioTarget >= 0
  readonly property var pendingNetwork: pending ? network(pending) : null
  readonly property var choices: {
    const buttons = []
    if (powerButton.enabled) buttons.push("power")
    if (refresh.enabled) buttons.push("scan")
    if (!busy) for (const row of rows) if (!row.changing) buttons.push("net/" + row.name)
    return buttons
  }

  function network(name) {
    return networks.find(n => n && n.name === name) || null
  }

  function personal(security) {
    return security === WifiSecurityType.WpaPsk || security === WifiSecurityType.Wpa2Psk
      || security === WifiSecurityType.Sae
  }

  function securityLabel(security) {
    if (security === WifiSecurityType.Open) return "Open"
    if (security === WifiSecurityType.Owe) return "Enhanced open"
    if (security === WifiSecurityType.Sae) return "WPA3"
    if (security === WifiSecurityType.Wpa2Psk) return "WPA2"
    if (security === WifiSecurityType.WpaPsk) return "WPA"
    if (security === WifiSecurityType.WpaEap || security === WifiSecurityType.Wpa2Eap
        || security === WifiSecurityType.Wpa3SuiteB192) return "Enterprise"
    return "Secured"
  }

  function move(delta) {
    if (!delta || !choices.length || editing) return
    const index = choices.indexOf(cursor)
    const next = index < 0 ? (delta < 0 ? choices.length - 1 : 0)
      : Math.max(0, Math.min(choices.length - 1, index + delta))
    cursor = choices[next]
    const rowIndex = rows.findIndex(row => "net/" + row.name === cursor)
    if (rowIndex >= 0) list.positionViewAtIndex(rowIndex, ListView.Contain)
  }

  function activate() {
    if (!choices.includes(cursor) || editing) return
    if (cursor === "power") toggleRadio()
    else if (cursor === "scan") rescan()
    else choose(cursor.slice(4))
  }

  function toggleRadio() {
    if (!powerButton.enabled) return
    notice = ""
    radioTarget = Networking.wifiEnabled ? 0 : 1
    timeout.restart()
    Networking.wifiEnabled = !!radioTarget
  }

  function rescan() {
    if (!refresh.enabled) return
    notice = ""
    // The device rate-limits scan requests. Keep its scanner alive only while visible.
    releaseScanner()
    scanDelay.restart()
    refreshing.restart()
  }

  function releaseScanner() {
    if (scanner) scanner.scannerEnabled = false
    scanner = null
  }

  function cancelPrompt() {
    passphrase.clear()
    promptName = ""
  }

  function prompt(name) {
    passphrase.clear()
    promptName = name
    Qt.callLater(function() { if (root.editing) passphrase.forceActiveFocus() })
  }

  function choose(name) {
    if (busy) return
    notice = ""
    const net = network(name)
    if (!net || net.stateChanging) return
    if (!net.connected && !net.known) {
      if (personal(net.security)) {
        prompt(name)
        return
      }
      if (net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe) {
        notice = "This network requires a configured network profile."
        return
      }
    }
    connecting = !net.connected
    pending = name
    timeout.restart()
    if (connecting) net.connect()
    else net.disconnect()
  }

  function submit() {
    const net = network(promptName)
    if (!net || net.connected || !personal(net.security)) {
      cancelPrompt()
      notice = "Network changed. Select it again."
      return
    }
    if (!passphrase.text.length || net.stateChanging || busy) return
    notice = ""
    connecting = true
    pending = promptName
    timeout.restart()
    // Quickshell hands the secret to NetworkManager directly over D-Bus.
    net.connectWithPsk(passphrase.text)
    cancelPrompt()
  }

  function finish(message) {
    timeout.stop()
    radioTarget = -1
    pending = ""
    notice = message || ""
  }

  function checkResult() {
    if (radioTarget >= 0 && Networking.wifiEnabled === !!radioTarget) finish("")
    if (pending && ((pendingNetwork && pendingNetwork.connected === connecting && !pendingNetwork.stateChanging)
        || (!connecting && wifi && !wifi.connected))) finish("")
  }

  onRowsChanged: checkResult()
  onScanTargetChanged: {
    releaseScanner()
    if (scanTarget) scanDelay.restart()
    else scanDelay.stop()
  }
  onPoweredChanged: {
    if (!powered && editing) cancelPrompt()
    checkResult()
  }

  Connections {
    target: root.pendingNetwork
    function onConnectionFailed(reason) {
      const net = root.pendingNetwork
      const retry = net && root.connecting && root.personal(net.security)
        && (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout)
      const name = root.pending
      root.finish(retry ? "Check the Wi-Fi password and try again." : "Could not connect to this network.")
      if (retry) root.prompt(name)
    }
  }

  Timer {
    id: timeout
    interval: root.radioTarget >= 0 ? 5000 : 30000
    onTriggered: root.finish("NetworkManager did not confirm the change.")
  }
  Timer {
    id: scanDelay
    interval: 120
    onTriggered: {
      if (!root.scanTarget) return
      root.scanner = root.scanTarget
      root.scanner.scannerEnabled = true
    }
  }
  Timer { id: refreshing; interval: 4000 }
  Component.onDestruction: releaseScanner()

  component Label: Text {
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    color: Commons.Color.foreground
    textFormat: Text.PlainText
    elide: Text.ElideRight
  }

  Column {
    id: body
    width: root.width
    spacing: Commons.Style.space(10)
    Row {
      id: header
      width: parent.width
      spacing: Commons.Style.space(6)
      Label {
        width: Math.max(0, header.width - (powerButton.visible ? powerButton.width + header.spacing : 0)
          - (refresh.visible ? refresh.width + header.spacing : 0))
        anchors.verticalCenter: parent.verticalCenter
        text: "Wi-Fi"
        font.pixelSize: Commons.Style.font.subtitle
        font.bold: true
      }
      Button {
        id: refresh
        visible: root.canScan && !root.editing
        enabled: visible && !root.busy && !refreshing.running
        hasCursor: root.cursor === "scan"
        text: refreshing.running ? "Scanning…" : "Refresh"
        bordered: true
        onClicked: root.rescan()
      }
      Button {
        id: powerButton
        visible: !!root.wifi && !root.editing
        enabled: visible && !root.hotspot && Networking.wifiHardwareEnabled && !root.busy
        hasCursor: root.cursor === "power"
        selected: root.powered
        text: root.powered ? "Turn off" : "Turn on"
        bordered: true
        onClicked: root.toggleRadio()
      }
    }

    Label {
      width: parent.width
      visible: text !== ""
      text: root.notice || (!root.available ? "NetworkManager is unavailable"
        : !root.wifi ? "No Wi-Fi adapter found" : !Networking.wifiHardwareEnabled ? "Wi-Fi is blocked"
        : root.radioTarget >= 0 ? "Switching Wi-Fi…" : !root.powered ? "Wi-Fi is off"
        : root.hotspot ? "Hotspot active" : !root.wifi.nmManaged ? "Wi-Fi adapter is unmanaged"
        : root.wired ? "Ethernet connected" : !root.rows.length ? "No nearby networks" : "")
      color: root.notice ? Commons.Color.warning : Commons.Color.foreground
      opacity: root.notice ? 1 : 0.75
      wrapMode: Text.Wrap
    }

    PanelSeparator { visible: root.rows.length > 0 || root.editing }

    Column {
      width: parent.width
      visible: root.editing
      spacing: Commons.Style.space(8)
      Label { width: parent.width; text: root.promptName; font.bold: true }
      TextField {
        id: passphrase
        width: parent.width
        placeholderText: "Wi-Fi password"
        password: true
        font.letterSpacing: text.length ? Math.round(Commons.Style.font.body * 0.25) : 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
        onAccepted: root.submit()
        Keys.onEscapePressed: function(event) {
          root.cancelPrompt()
          event.accepted = true
        }
      }
      Row {
        anchors.right: parent.right
        spacing: Commons.Style.space(6)
        Button { text: "Cancel"; bordered: true; onClicked: root.cancelPrompt() }
        Button {
          text: "Connect"
          enabled: passphrase.text.length > 0 && !root.busy
          selected: true
          bordered: true
          onClicked: root.submit()
        }
      }
    }

    ListView {
      id: list
      visible: !root.editing && root.rows.length > 0
      width: parent.width
      height: Math.min(contentHeight, Commons.Style.space(330))
      clip: true
      spacing: Commons.Style.space(4)
      boundsBehavior: Flickable.StopAtBounds
      model: root.rows
      delegate: Item {
        id: row
        required property var modelData
        width: list.width
        height: Math.max(labels.implicitHeight, action.implicitHeight) + Commons.Style.space(6)
        Column {
          id: labels
          width: Math.max(0, row.width - action.width - Commons.Style.space(8))
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(2)
          Label {
            width: parent.width
            text: row.modelData.name
            font.bold: row.modelData.connected
          }
          Label {
            width: parent.width
            opacity: 0.75
            text: {
              const net = row.modelData
              return (net.connected ? "Connected · " : net.known ? "Saved · " : "")
                + root.securityLabel(net.security) + (net.strength > 0 ? " · " + net.strength + "%" : "")
            }
          }
        }
        Button {
          id: action
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: Commons.Style.space(105)
          horizontalPadding: Commons.Style.space(4)
          verticalPadding: Commons.Style.space(5)
          bordered: true
          enabled: !root.busy && !row.modelData.changing
          hasCursor: root.cursor === "net/" + row.modelData.name
          text: root.pending === row.modelData.name || row.modelData.changing ? "Working…"
            : row.modelData.connected ? "Disconnect" : "Connect"
          onClicked: root.choose(row.modelData.name)
        }
      }
    }
  }
}
