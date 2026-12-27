import QtQuick
import Quickshell
import Quickshell.Io

// Apps from shell.json whose notifications still show over a fullscreen window or during Do Not Disturb.
Item {
  id: root

  property var overFullscreen: []
  property var overDoNotDisturb: []

  function names(value) {
    return Array.isArray(value) ? value.map(String) : []
  }

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      var config = {}
      try { config = JSON.parse(text()).importantNotifications || {} } catch (e) {}
      root.overFullscreen = root.names(config.overFullscreen)
      root.overDoNotDisturb = root.names(config.overDoNotDisturb)
    }
    onFileChanged: reload()
  }
}
