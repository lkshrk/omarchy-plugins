import QtQuick
import Quickshell
import "Plugin"
import "Plugin/Delivery.js" as Delivery

ShellRoot {
  id: test
  Service { id: service }
  Important { id: important }
  property int failed: 0
  function is(actual, expected, what) { if (actual !== expected) { failed++; console.log("NOTIFICATIONS-FAIL " + what + ": '" + actual + "'") } }

  Timer {
    interval: 700; running: true
    onTriggered: {
      function quiet(app, urgency, dnd, full) { return Delivery.quietReason({ app: app, urgency: urgency }, dnd, full, important) }
      test.is(quiet("Chat", 1, false, false), "", "normal notifications show")
      test.is(quiet("Chat", 1, false, true), "fullscreen", "other apps wait during fullscreen")
      test.is(quiet("Chat", 2, false, true), "", "critical ones show over fullscreen")
      test.is(quiet("Signal", 1, false, true), "", "a chosen app shows over fullscreen")
      test.is(quiet("Signal", 2, true, false), "silenced", "Do Not Disturb holds an app chosen for fullscreen only")
      test.is(quiet("Agent", 1, true, false), "", "a chosen app shows during Do Not Disturb")
      test.is(quiet("Quiet", 1, true, false), "", "an app chosen for Do Not Disturb only shows during it")
      test.is(quiet("Quiet", 1, true, true), "fullscreen", "but not over fullscreen")
      test.is(quiet("Agent", 1, true, true), "", "an app chosen for both shows during both")
      test.is(quiet("Chat", 2, true, true), "silenced", "Do Not Disturb holds critical chat messages")
      test.is(Delivery.quietReason({ app: "Signal", urgency: 1 }, false, true), "fullscreen", "works without the settings")
      if (!test.failed) console.log("NOTIFICATIONS-OK")
      Qt.exit(0)
    }
  }
}
