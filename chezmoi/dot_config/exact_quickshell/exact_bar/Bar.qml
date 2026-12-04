pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules as Modules
import qs.components as Components
import qs.services as Services

Scope {
  id: root

  required property ShellScreen screen

  readonly property int barHeight: 30
  readonly property int horizontalMargin: 10
  readonly property int widgetSpacing: 5
  readonly property color color: Qt.rgba(30 / 255, 30 / 255, 40 / 255, 0.72)

  component BarLeft: RowLayout {
    spacing: root.widgetSpacing

    Modules.ActiveWindowWidget { Layout.fillHeight: true }
  }

  component BarCenter: RowLayout {
    spacing: root.widgetSpacing

    Modules.WorkspacesWidget {
      screen: root.screen
      Layout.fillHeight: true
    }
  }

  component BarRight: RowLayout {
    spacing: root.widgetSpacing

    Modules.SystemTrayWidget {
      id: tray
      Layout.fillHeight: true
    }

    Rectangle {
      visible: tray.visible
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Item {
      Layout.fillHeight: true
      implicitWidth: Math.max(volume.implicitWidth, volumeReserve.implicitWidth)

      Modules.VolumeWidget {
        id: volume
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
      }

      RowLayout {
        id: volumeReserve
        visible: false
        spacing: 8
        Components.NerdIcon { glyph: Components.NerdGlyphs.microphone }
        RowLayout {
          spacing: 4
          Components.NerdIcon { glyph: Components.NerdGlyphs.speakerBoost; iconSize: 15 }
          Components.BarText { text: "500%" }
        }
      }
    }

    Rectangle {
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Item {
      visible: battery.battery !== null
      Layout.fillHeight: true
      implicitWidth: Math.max(battery.implicitWidth, batteryReserve.implicitWidth)

      Modules.BatteryWidget {
        id: battery
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
      }

      RowLayout {
        id: batteryReserve
        visible: false
        spacing: 4
        Components.NerdIcon { glyph: Components.NerdGlyphs.charging; iconSize: 13 }
        Components.NerdIcon { glyph: Components.NerdGlyphs.batteryFull; iconSize: 13; Layout.leftMargin: -2 }
        Components.BarText { text: "100%" }
      }
    }

    Rectangle {
      visible: battery.battery !== null
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Item {
      Layout.fillHeight: true
      implicitWidth: Math.max(systemLoad.implicitWidth, systemReserve.implicitWidth)

      Modules.SystemLoadWidget {
        id: systemLoad
        reserveWidth: systemReserve.implicitWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
      }

      RowLayout {
        id: systemReserve
        visible: false
        spacing: 4
        Components.NerdIcon { glyph: Components.NerdGlyphs.cpu }
        Components.BarText { text: "100%" }
        Text { text: "/"; font.family: "Monaspace Krypton"; font.pixelSize: 14 }
        Components.NerdIcon { glyph: Components.NerdGlyphs.memory }
        Components.BarText {
          text: `${Services.SystemLoad.memory.total > 0 ? (Services.SystemLoad.memory.total / (1024 * 1024)).toFixed(1) : "--"}G: 100%`
        }
      }
    }

    Rectangle {
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Modules.KeyboardLayoutWidget { Layout.fillHeight: true }

    Rectangle {
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Modules.ClockWidget { Layout.fillHeight: true }
  }

  PanelWindow {
    screen: root.screen
    color: "transparent"

    anchors {
      top: true
      left: true
      right: true
    }

    implicitHeight: root.barHeight

    RowLayout {
      spacing: 0
      anchors.fill: parent
      anchors.leftMargin: root.horizontalMargin
      anchors.rightMargin: root.horizontalMargin

      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Rectangle {
          anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 2; bottomMargin: 2 }
          width: leftContent.implicitWidth + 16
          radius: 8
          color: root.color
          BarLeft { id: leftContent; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } }
        }
      }

      Rectangle {
        Layout.fillHeight: true
        Layout.topMargin: 2
        Layout.bottomMargin: 2
        implicitWidth: centerContent.implicitWidth + 16
        radius: 8
        color: root.color
        BarCenter { id: centerContent; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } }
      }

      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Rectangle {
          anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 2; bottomMargin: 2 }
          width: rightContent.implicitWidth + 16
          radius: 8
          color: root.color
          BarRight { id: rightContent; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } }
        }
      }
    }
  }
}
