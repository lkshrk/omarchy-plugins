import QtQuick
import QtTest
import Quickshell
import "Plugin"

ShellRoot {
  id: test
  property string typed: ""
  property int step: 0
  function check(ok, what) { if (!ok) { console.log("LOCK-FAIL " + what); Qt.exit(1) } }

  Service { id: service }
  TestEvent { id: keys }

  FloatingWindow {
    implicitWidth: 800; implicitHeight: 600; visible: true
    LockView {
      id: view
      anchors.fill: parent
      displayAsleep: service.displayAsleep
      passwordText: test.typed
      onPasswordTextEdited: function(password) { test.typed = password }
      onWakeRequested: service.runWake()
    }
  }

  function press(key) { keys.keyClick(key, Qt.NoModifier, -1) }

  Timer {
    interval: 700; repeat: true; running: true
    onTriggered: {
      test.step += 1
      if (test.step === 2) {
        test.press(Qt.Key_A)
        test.check(test.typed.length === 1, "typing reaches the password while the screens are on")
        test.typed = ""
        service.runBlank()
        test.press(Qt.Key_B); test.press(Qt.Key_C)
        test.check(test.typed === "", "the key that wakes the screens stays out of the password")
      }
      if (test.step === 3) {
        test.press(Qt.Key_D)
        test.check(test.typed.length === 1, "typing works again after the wake")
        view.primary = false
        test.press(Qt.Key_E)
        test.check(test.typed.length === 2, "typing on a side screen still reaches the password")
        test.check(!service.currentlyLocked(), "the test never locks")
        test.check(service.mainScreenName() === "", "an unknown main monitor leaves the field on every screen")
        console.log("LOCK-OK"); Qt.exit(0)
      }
    }
  }
}
