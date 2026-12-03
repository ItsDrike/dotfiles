pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property string layout: ""
  property string keyboardName: ""
  property var layouts: []
  property int activeIndex: -1
  property bool refreshPending: false

  function select(index: int): void {
    if (!keyboardName || index < 0 || index >= layouts.length || switchLayout.running)
      return
    switchLayout.command = ["hyprctl", "switchxkblayout", keyboardName, String(index)]
    switchLayout.running = true
  }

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
          const variants = (keyboard?.variant ?? "").split(",")
          const index = keyboard?.active_layout_index
          root.keyboardName = keyboard?.name ?? ""
          root.layouts = keyboard && layouts.some(layout => layout.trim())
            ? layouts.map((layout, i) => ({ code: layout.trim(), variant: (variants[i] ?? "").trim() })) : []
          root.activeIndex = Number.isInteger(index) && index >= 0 && index < root.layouts.length ? index : -1
          root.layout = root.activeIndex >= 0 && root.layouts[root.activeIndex].code
            ? root.layouts[root.activeIndex].code.toUpperCase() : (keyboard?.active_keymap ?? "")
        } catch (error) {
          root.layout = ""
          root.keyboardName = ""
          root.layouts = []
          root.activeIndex = -1
          console.warn("Could not parse Hyprland keyboard layouts:", error)
        }
      }
    }

    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0) {
        root.layout = ""
        root.keyboardName = ""
        root.layouts = []
        root.activeIndex = -1
        console.warn("Could not query Hyprland keyboards:", exitCode, exitStatus)
      }
      if (root.refreshPending) {
        root.refreshPending = false
        root.refresh()
      }
    }
  }

  Process {
    id: switchLayout
    stdout: StdioCollector {
      onStreamFinished: {
        if (text.trim() !== "ok")
          console.warn("Could not switch keyboard layout:", text.trim())
      }
    }
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0)
        console.warn("Could not switch keyboard layout:", exitCode, exitStatus)
      root.refresh()
    }
  }

  Timer {
    interval: 30000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }
}
