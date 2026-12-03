pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.components as Components

RowLayout {
  spacing: 4
  visible: SystemTray.items.values.length > 0

  Repeater {
    model: SystemTray.items.values.slice().sort((a, b) => {
      const aKey = a.id || a.title || ""
      const bKey = b.id || b.title || ""
      return aKey < bKey ? -1 : aKey > bKey ? 1 : 0
    })

    Components.WidgetClickable {
      id: item
      required property SystemTrayItem modelData

      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      hoverColor: "#d92b2b65"
      wheelEnabled: true
      Layout.fillHeight: true

      onClicked: event => {
        if (event.button === Qt.RightButton || (event.button === Qt.LeftButton && modelData.onlyMenu)) {
          if (modelData.hasMenu)
            menu.open()
        } else if (event.button === Qt.LeftButton) {
          modelData.activate()
        } else if (event.button === Qt.MiddleButton) {
          modelData.secondaryActivate()
        }
      }
      onWheel: event => {
        if (event.angleDelta.y !== 0)
          modelData.scroll(event.angleDelta.y / 120, false)
        else if (event.angleDelta.x !== 0)
          modelData.scroll(event.angleDelta.x / 120, true)
      }

      Item {
        implicitWidth: 22
        implicitHeight: 22

        IconImage {
          id: icon
          anchors.centerIn: parent
          source: item.modelData.icon
          implicitSize: 18
        }
      }

      property var menuAnchor: TrayMenu {
        id: menu
        menu: item.modelData.menu
        anchor {
          item: icon
          edges: Edges.Left | Edges.Bottom
          gravity: Edges.Right | Edges.Bottom
          adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
        }
      }
    }
  }
}
