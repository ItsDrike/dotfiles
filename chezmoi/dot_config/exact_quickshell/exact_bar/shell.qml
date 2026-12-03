//@ pragma UseQApplication

import Quickshell
import Quickshell.Hyprland
import QtQuick


ShellRoot {
  Connections {
    target: Hyprland

    function onRawEvent(event: HyprlandEvent): void {
      const name = event.name
      if (name.endsWith("v2"))
        return
      if (["workspace", "moveworkspace", "focusedmon", "activespecial"].includes(name) || name.includes("monitor")) {
        Hyprland.refreshMonitors()
        Hyprland.refreshWorkspaces()
      } else if (name.includes("workspace") || ["openwindow", "closewindow", "movewindow", "fullscreen"].includes(name)) {
        Hyprland.refreshWorkspaces()
      }
      if (["openwindow", "closewindow", "movewindow"].includes(name))
        Hyprland.refreshToplevels()
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      Bar {
        required property ShellScreen modelData
        screen: modelData
      }
    }
  }
}
