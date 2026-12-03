import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.WidgetClickable {
  id: root

  property real reserveWidth: 0

  onClicked: popup.visible = !popup.visible

  property var popup: SystemLoadPopup {
    anchor {
      item: root
      edges: Edges.Bottom
      gravity: Edges.Bottom
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
    }
  }

  RowLayout {
    spacing: 4

    Components.NerdIcon {
      id: cpuIcon
      glyph: Components.NerdGlyphs.cpu
      color: "#4e9f58"
      Layout.fillHeight: true
    }

    Components.BarText {
      id: cpuText
      text: Services.SystemLoad.cpuPercent < 0 ? "--%" : `${Math.round(Services.SystemLoad.cpuPercent)}%`
      Layout.fillHeight: true
    }

    Text {
      id: slash
      Layout.leftMargin: Math.max(0, (root.reserveWidth - cpuIcon.implicitWidth - cpuText.implicitWidth - slash.implicitWidth - memoryIcon.implicitWidth - memoryText.implicitWidth - 16) / 4)
      Layout.rightMargin: Layout.leftMargin
      text: "/"
      color: "#585b70"
      font.family: "Monaspace Krypton"
      font.pixelSize: 14
    }

    Components.NerdIcon {
      id: memoryIcon
      glyph: Components.NerdGlyphs.memory
      color: "#eba0ac"
      Layout.fillHeight: true
    }

    Components.BarText {
      id: memoryText
      text: Services.SystemLoad.memoryPercent < 0 ? "--G: --%" : `${Services.SystemLoad.memoryUsedGiB.toFixed(1)}G: ${Math.round(Services.SystemLoad.memoryPercent)}%`
      Layout.fillHeight: true
    }
  }
}
