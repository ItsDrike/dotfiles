pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.WidgetClickable {
  id: root

  onClicked: {
    Services.KeyboardLayout.refresh()
    menu.visible = !menu.visible
    if (menu.visible)
      menuContent.forceActiveFocus()
  }

  RowLayout {
    spacing: 4

    Components.NerdIcon {
      glyph: Components.NerdGlyphs.keyboard
      color: "#cba6f7"
      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.KeyboardLayout.layout || "--"
      Layout.fillHeight: true
    }
  }

  property var popup: PopupWindow {
    id: menu
    anchor {
      item: root
      edges: Edges.Bottom
      gravity: Edges.Bottom
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
    }
    color: "transparent"
    grabFocus: true
    readonly property int columns: Services.KeyboardLayout.layouts.length >= 5 ? 3 : 2
    implicitWidth: 24 + columns * 86
    implicitHeight: 52 + Math.min(210, Math.max(70, Math.ceil(Services.KeyboardLayout.layouts.length / columns) * 70))

    Rectangle {
      anchors.fill: parent
      radius: 8
      color: "#1e1e2e"
      border.color: "#585b70"

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.ArrowCursor
      }

      RowLayout {
        id: heading
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 16
        spacing: 6

        Components.NerdIcon {
          glyph: Components.NerdGlyphs.keyboard
          color: "#cba6f7"
          iconSize: 13
          Layout.preferredHeight: 14
        }

        Text {
          text: "Layouts"
          color: "#a6adc8"
          font.family: "Monaspace Krypton"
          font.pixelSize: 12
        }
      }

      GridView {
        id: menuContent
        anchors.top: heading.bottom
        anchors.topMargin: 12
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 8
        cellWidth: width / menu.columns
        cellHeight: 70
        clip: true
        focus: true
        model: Services.KeyboardLayout.layouts
        currentIndex: Services.KeyboardLayout.activeIndex

        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape) {
            menu.visible = false
          } else if ((event.key === Qt.Key_Right || event.key === Qt.Key_Left || event.key === Qt.Key_Down || event.key === Qt.Key_Up) && count > 0) {
            const step = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Down ? menu.columns : -menu.columns
            currentIndex = Math.max(0, Math.min(count - 1, currentIndex + step))
            positionViewAtIndex(currentIndex, GridView.Contain)
          } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && currentIndex >= 0) {
            Services.KeyboardLayout.select(currentIndex)
            menu.visible = false
          } else {
            return
          }
          event.accepted = true
        }

        delegate: Item {
          id: tile
          required property int index
          required property var modelData
          width: menuContent.cellWidth
          height: menuContent.cellHeight

          Rectangle {
            x: 4 + (tile.index >= menuContent.count - menuContent.count % menu.columns ? (menu.columns - menuContent.count % menu.columns) * menuContent.cellWidth / 2 : 0)
            y: 4
            width: parent.width - 8
            height: parent.height - 8
            radius: 8
            readonly property bool selected: tile.index === Services.KeyboardLayout.activeIndex
            color: selected ? "#403654" : mouse.containsMouse ? "#36364d" : "#29293e"
            border.color: selected ? "#cba6f7" : (menuContent.activeFocus && menuContent.currentIndex === tile.index ? "#9399b2" : "#45475a")
            border.width: 1

            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
              anchors.top: parent.top
              anchors.horizontalCenter: parent.horizontalCenter
              width: 24
              height: 3
              radius: 2
              color: "#cba6f7"
              visible: parent.selected
            }

            Column {
              anchors.centerIn: parent
              spacing: 4

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.modelData.code.toUpperCase()
                color: "#cdd6f4"
                font.family: "Monaspace Krypton"
                font.pixelSize: 18
                font.bold: true
              }

              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.modelData.variant || "default"
                color: "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
                width: Math.min(implicitWidth, menuContent.cellWidth - 24)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
              }
            }

            MouseArea {
              id: mouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                Services.KeyboardLayout.select(tile.index)
                menu.visible = false
              }
            }
          }
        }
      }
    }
  }
}
