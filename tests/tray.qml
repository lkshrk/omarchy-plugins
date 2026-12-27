import QtQuick
import Quickshell
import "Plugin"
import "Plugin/TrayModel.js" as TrayModel

ShellRoot {
  id: test
  property int failed: 0
  property string saved: ""
  function is(actual, expected, what) { if (actual !== expected) { failed++; console.log("TRAY-FAIL " + what + ": '" + actual + "'") } }

  QtObject {
    id: fakeBar
    property color foreground: "white"
    property string fontFamily: "monospace"
    property bool vertical: false
    property int barSize: 26
    property string position: "top"
    property var layoutConfig: ({})
    property var shell: ({ updateEntryInline: function(id, entry) { test.saved = JSON.stringify(entry) } })
  }
  Item { id: anchor }
  Tray {
    id: tray
    bar: fakeBar
    moduleName: "lkshrk.tray"
    settings: ({
      pinned: ["a"], hidden: ["b"],
      menus: [
        { title: "Launcher", click: "echo click >> \"$HOME/ran\"", items: [
          { text: "Play", icon: "~/game.png", command: "echo play >> \"$HOME/ran\"" },
          { text: "Plain" }, { separator: true }, { text: "Quit", icon: "/icons/quit.png", command: "echo quit >> \"$HOME/ran\"" }] },
        { title: "Clickonly", click: "true" }, { title: "", click: "echo untitled >> \"$HOME/ran\"" }, null
      ]
    })
  }

  Timer {
    interval: 700; running: true
    onTriggered: {
      var item = { id: "wine-0x1-0", title: "LAUNCHER", hasMenu: false, menu: null }
      tray.openTrayMenu(item, anchor, null)
      var rows = tray.currentChildren
      test.is(tray.trayMenuOpen, true, "opens the custom menu")
      test.is(rows.length, 4, "with all rows")
      test.is(rows[0].icon, "file://" + Quickshell.env("HOME") + "/game.png", "finds an icon in the home folder")
      test.is(rows[1].icon, "", "a row needs no icon")
      test.is(rows[2].isSeparator, true, "has the separator")
      test.is(rows[3].icon, "file:///icons/quit.png", "finds an icon by path")
      rows[0].triggered()
      rows[1].triggered()
      test.is(tray.customClick(item), true, "runs the custom click")
      test.is(tray.customClick({ title: "Other" }), false, "leaves other icons' clicks alone")
      test.is(tray.customClick({ title: "" }), false, "an icon without a title matches nothing")
      tray.close()

      var stock = { id: "x", title: "Other", hasMenu: true, menu: null, display: function() { stock.shown = true } }
      tray.openTrayMenu(stock, stockAnchor, { x: 0, y: 0 })
      test.is(stock.shown, true, "other icons keep their own menu")
      test.is(tray.customRows, null, "and lose the custom rows")
      tray.openTrayMenu({ id: "wine-0x2-0", title: "Clickonly", hasMenu: false }, anchor, null)
      test.is(tray.trayMenuOpen, false, "without items the app's own menu opens")
      test.is(TrayModel.customMenu({ title: "x" }, undefined), null, "works without menus")

      tray.togglePin("c")
      var saved = JSON.parse(test.saved)
      test.is(saved.pinned.join(), "a,c", "pinning saves the pin")
      test.is(saved.menus.length, 4, "and keeps the menus")
      if (!test.failed) console.log("TRAY-OK")
      wait.start()
    }
  }
  property var stockAnchor: ({ QsWindow: { window: null, contentItem: { mapFromItem: function() { return { x: 0, y: 0 } } } } })
  Timer { id: wait; interval: 500; onTriggered: Qt.exit(0) }
}
