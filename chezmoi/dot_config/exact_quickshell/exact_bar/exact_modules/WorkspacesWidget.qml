pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import QtQuick

Item {
  id: root

  required property ShellScreen screen
  readonly property var monitor: Hyprland.monitorFor(screen)
  property real wheelRemainder: 0
  readonly property var scratchpad: Hyprland.workspaces.values.find(w => w.name === "special:special") ?? null
  readonly property bool scratchpadOpen: monitor?.lastIpcObject?.specialWorkspace?.name === "special:special"
  readonly property bool scratchpadOpenAnywhere: Hyprland.monitors.values.some(m => m.lastIpcObject?.specialWorkspace?.name === "special:special")

  implicitWidth: slots.implicitWidth
  implicitHeight: 30

  function focusWorkspace(id: int): void {
    Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id}, on_current_monitor = true })`)
  }

  function scroll(delta: real): void {
    wheelRemainder += delta
    if (Math.abs(wheelRemainder) >= 120) {
      const direction = wheelRemainder > 0 ? -1 : 1
      wheelRemainder = 0
      const current = Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
      focusWorkspace(((current - 1 + direction + 9) % 9) + 1)
    }
  }

  Row {
    id: slots
    anchors.verticalCenter: parent.verticalCenter
    spacing: root.scratchpadOpenAnywhere || (root.scratchpad?.toplevels.values.length ?? 0) > 0 ? 1 : 2

    Repeater {
      model: 9

      delegate: Item {
        id: slot
        required property int index
        readonly property int workspaceId: index + 1
        readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === workspaceId) ?? null
        readonly property bool local: workspace !== null && root.monitor?.activeWorkspace === workspace
        readonly property bool remote: workspace !== null && !local && workspace.active
        readonly property bool focused: workspace?.focused ?? false
        readonly property int windowCount: workspace?.toplevels.values.length ?? 0

        width: root.scratchpadOpenAnywhere || (root.scratchpad?.toplevels.values.length ?? 0) > 0 ? 24 : 26
        height: 30

        Rectangle {
          anchors.centerIn: parent
          width: 24
          height: 24
          radius: 12
          color: slot.local ? (slot.focused ? "#89b4fa" : "#585b70") : (pointer.containsMouse ? "#45475a" : "transparent")
          border.width: slot.remote ? (slot.focused ? 2 : 1) : 0
          border.color: slot.focused ? "#89b4fa" : "#a6adc8"

          Text {
            anchors.centerIn: parent
            text: slot.workspaceId
            font.family: "Monaspace Krypton"
            font.pixelSize: 14
            color: slot.local && slot.focused ? "#1e1e2e" : (slot.local || slot.remote || slot.windowCount > 0 ? "#cdd6f4" : "#6c7086")
          }
        }

        MouseArea {
          id: pointer
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.focusWorkspace(slot.workspaceId)
          onWheel: event => root.scroll(event.angleDelta.y)
        }

        PopupWindow {
          anchor.item: slot
          anchor.edges: Edges.Bottom
          anchor.gravity: Edges.Bottom
          visible: pointer.containsMouse
          color: "transparent"
          implicitWidth: tooltip.implicitWidth + 24
          implicitHeight: tooltip.implicitHeight + 16

          Rectangle {
            anchors.fill: parent
            radius: 8
            color: "#1e1e2e"
            border.color: "#585b70"

            Text {
              id: tooltip
              anchors.centerIn: parent
              text: `Workspace ${slot.workspaceId}\nMonitor: ${slot.workspace?.monitor?.name ?? "None"}\nWindows: ${slot.windowCount}\nFullscreen: ${slot.workspace?.hasFullscreen ? "Yes" : "No"}`
              font.family: "Monaspace Krypton"
              font.pixelSize: 12
              lineHeight: 1.2
              color: "#cdd6f4"
            }
          }
        }
      }
    }

    Item {
      width: visible ? 24 : 0
      height: 30
      visible: root.scratchpadOpenAnywhere || (root.scratchpad?.toplevels.values.length ?? 0) > 0

      Text {
        anchors.centerIn: parent
        text: "S"
        font.family: "Monaspace Krypton"
        font.pixelSize: 14
        color: root.scratchpadOpen ? "#89b4fa" : "#6c7086"
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Hyprland.dispatch('hl.dsp.workspace.toggle_special("")')
        onWheel: event => root.scroll(event.angleDelta.y)
      }
    }
  }
}
