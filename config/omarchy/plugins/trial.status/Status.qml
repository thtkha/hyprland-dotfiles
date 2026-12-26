pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  property var sample: ({})
  readonly property string scriptPath: decodeURIComponent(
    Qt.resolvedUrl("metrics.py").toString().replace(/^file:\/\//, "")
  )

  Process {
    command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "/usr/bin/python3", "-IB", root.scriptPath]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        try {
          root.sample = JSON.parse(line)
        } catch (error) {
          console.warn("Status widget: invalid metrics sample")
        }
      }
    }
    onExited: root.sample = ({})
  }
}
