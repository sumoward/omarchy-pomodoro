import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

BarWidget {
  id: root
  moduleName: "sumoward.pomodoro"

  readonly property string program: decodeURIComponent(Qt.resolvedUrl("omarchy-pomodoro").toString().replace(/^file:\/\//, ""))
  readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy-pomodoro/state"
  property var state: null
  property bool refreshPending: false
  property bool error: false
  property double now: Date.now()
  readonly property bool active: state !== null && state.mode === "running"
  readonly property int remaining: state === null ? 0 : active
    ? Math.max(0, Math.min(state.duration, state.deadline - Math.floor(now / 1000)))
    : state.remaining

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (statusProcess.running) refreshPending = true
    else statusProcess.running = true
  }

  Component.onCompleted: refresh()

  FileView {
    path: root.state === null ? "" : root.statePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.refresh()
  }

  Timer {
    interval: 250
    repeat: true
    running: root.active
    onTriggered: {
      root.now = Date.now()
      if (root.remaining === 0 && !statusProcess.running) root.refresh()
    }
  }

  Process {
    id: statusProcess
    command: [root.program, "status", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!text.trim()) return
        root.now = Date.now()
        root.state = JSON.parse(text)
      }
    }
    onExited: function(exitCode) {
      root.error = exitCode !== 0
      if (root.refreshPending) {
        root.refreshPending = false
        Qt.callLater(root.refresh)
      }
    }
  }

  Process {
    id: actionProcess
    onExited: function(exitCode) {
      if (exitCode === 0) root.refresh()
      else root.error = true
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: {
      if (root.error || !root.state) return "Pomodoro"
      var minutes = Math.floor(root.remaining / 60)
      var seconds = root.remaining % 60
      return root.state.label + " " + String(minutes).padStart(2, "0") + ":" + String(seconds).padStart(2, "0")
    }
    dimmed: root.state !== null && root.state.mode === "paused"
    fixedHeight: vertical ? labelWidth + 16 : -1
    textRotation: vertical ? 90 : 0
    tooltipText: root.error ? "Pomodoro could not run. Try omarchy-pomodoro status in a terminal."
      : root.state ? root.state.tooltip : "Pomodoro is loading"
    onPressed: function(mouseButton) {
      if (actionProcess.running) return
      const action = mouseButton === Qt.RightButton ? "reset" : mouseButton === Qt.MiddleButton ? "skip" : "toggle"
      actionProcess.command = [root.program, action]
      actionProcess.running = true
    }
  }
}
