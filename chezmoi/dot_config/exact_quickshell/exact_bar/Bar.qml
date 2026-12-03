pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules as Modules

Scope {
  id: root

  required property ShellScreen screen

  readonly property int barHeight: 30
  readonly property int horizontalMargin: 10
  readonly property int widgetSpacing: 5
  readonly property color color: Qt.rgba(30 / 255, 30 / 255, 40 / 255, 0.65)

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

    Modules.VolumeWidget { Layout.fillHeight: true }

    Rectangle {
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Modules.BatteryWidget {
      id: battery
      Layout.fillHeight: true
    }

    Rectangle {
      visible: battery.visible
      Layout.preferredWidth: 1
      Layout.preferredHeight: 16
      Layout.leftMargin: 3
      Layout.rightMargin: 3
      color: "#585b70"
    }

    Modules.SystemLoadWidget { Layout.fillHeight: true }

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
    color: root.color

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

        BarLeft {
          anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
          }
        }
      }

      BarCenter {
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignVCenter
      }

      Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        BarRight {
          anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
          }
        }
      }
    }
  }
}
