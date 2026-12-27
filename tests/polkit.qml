import QtQuick
import Quickshell
import "Plugin"

ShellRoot {
  PolkitAgent { id: agent }
  Timer {
    interval: 500; running: true
    onTriggered: {
      var ok = agent.panelWindow === agent.stubPanel && agent.stubPanel.screen === Quickshell.screens[0] && Quickshell.screens.length > 0
      console.log(ok ? "POLKIT-OK" : "POLKIT-FAIL"); Qt.exit(0)
    }
  }
}
