import QtQuick
import Quickshell
import "Plugin"
import "Plugin/Place.js" as Place

ShellRoot {
  id: test
  Emojis { id: emojis }
  property int failed: 0
  function is(actual, expected, what) { if (actual !== expected) { failed++; console.log("EMOJIS-FAIL " + what + ": '" + actual + "'") } }

  Timer {
    interval: 500; running: true
    onTriggered: {
      var screens = [{ name: "a", x: 0, y: 0, width: 1000, height: 800 }, { name: "b", x: 1000, y: 0, width: 1000, height: 800 }]
      test.is(Place.parse("{}"), null, "no active window")
      test.is(Place.parse("oops"), null, "an unreadable answer")
      test.is(Place.screenOf({ x: 900, y: 0, w: 400, h: 400 }, screens).name, "b", "the screen holding the window's middle")
      test.is(Place.screenOf({ x: 700, y: 0, w: 400, h: 400 }, screens).name, "a", "a window reaching into the next screen")
      test.is(Place.screenOf({ x: 5000, y: 0, w: 10, h: 10 }, screens), null, "a window outside every screen")
      test.is(Place.offset(100, 600, 200, 1000), 300, "centred over the window")
      test.is(Place.offset(0, 100, 200, 1000), 40, "kept off the near edge")
      test.is(Place.offset(900, 100, 200, 1000), 760, "kept off the far edge")

      var stock = emojis.stub, screen = Quickshell.screens[0]
      emojis.wanted = true
      emojis.show(JSON.stringify({ address: "0xa1", at: [screen.x + 200, screen.y + 200], size: [300, 200] }))
      test.is(emojis.opened, true, "opens")
      test.is(stock.panel.screen, screen, "on the window's screen")
      test.is(stock.panel.focusConfirmed, true, "without waiting for the focused monitor")
      test.is(stock.card.x, Place.offset(200, 300, 100, screen.width), "over the window, across")
      test.is(stock.card.y, Place.offset(200, 200, 60, screen.height), "over the window, down")
      emojis.show("{}")
      test.is(emojis.opened, true, "opens without a window")
      test.is(stock.card.anchors.centerIn, stock.card.parent, "in the middle again")
      test.is(stock.panel.screen, null, "on the screen Omarchy picks")
      emojis.show(JSON.stringify({ address: "0xa1", at: [screen.x + 200, screen.y + 200], size: [300, 200] }))
      test.is(stock.card.x, Place.offset(200, 300, 100, screen.width), "and over a window after that")
      emojis.close()
      test.is(emojis.opened, false, "closes")
      stock.applySelected("X")
      test.is(stock.dismissed, 1, "picking closes the picker")
      if (!test.failed) console.log("EMOJIS-OK")
      wait.start()
    }
  }
  Timer { id: wait; interval: 400; onTriggered: Qt.exit(0) }
}
