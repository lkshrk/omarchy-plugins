import QtQuick
import Quickshell.Io

Item {
  id: root

  Process {
    id: doorbell
    command: [Qt.resolvedUrl("doorbell").toString().replace(/^file:\/\//, "")]
    running: true
    // Exit code 2 means the settings are incomplete, so starting again would not help.
    onExited: function(code) { if (code !== 2) restart.start() }
  }

  Timer {
    id: restart
    interval: 60000
    onTriggered: doorbell.running = true
  }
}
