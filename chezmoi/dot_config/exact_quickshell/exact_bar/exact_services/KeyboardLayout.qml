pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property string layout: ""
  property bool refreshPending: false

  function refresh(): void {
    if (devices.running)
      refreshPending = true
    else
      devices.running = true
  }

  Component.onCompleted: refresh()

  Connections {
    target: Hyprland
    function onRawEvent(event: HyprlandEvent): void {
      if (event.name === "activelayout")
        root.refresh()
    }
  }

  Process {
    id: devices
    command: ["hyprctl", "-j", "devices"]

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const keyboard = JSON.parse(text).keyboards.find(device => device.main)
          const layouts = (keyboard?.layout ?? "").split(",")
          const index = keyboard?.active_layout_index
          root.layout = Number.isInteger(index) && index >= 0 && index < layouts.length && layouts[index].trim()
            ? layouts[index].trim().toUpperCase() : (keyboard?.active_keymap ?? "")
        } catch (error) {
          root.layout = ""
          console.warn("Could not parse Hyprland keyboard layouts:", error)
        }
      }
    }

    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0) {
        root.layout = ""
        console.warn("Could not query Hyprland keyboards:", exitCode, exitStatus)
      }
      if (root.refreshPending) {
        root.refreshPending = false
        root.refresh()
      }
    }
  }

  Timer {
    interval: 30000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }
}
