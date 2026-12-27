import QtQuick
import Quickshell.Io

Item {
  id: root

  readonly property string script: Qt.resolvedUrl("vram-watch").toString().replace(/^file:\/\//, "")

  Process {
    id: watcher
    // pdeathsig: a crashed shell would otherwise leave a second watcher behind.
    command: ["setpriv", "--pdeathsig", "TERM", "systemd-cat", "--identifier", "vram-watch", decodeURIComponent(root.script)]
    running: true
    onExited: restart.start()
  }

  Timer {
    id: restart
    interval: 60000
    onTriggered: watcher.running = true
  }
}
