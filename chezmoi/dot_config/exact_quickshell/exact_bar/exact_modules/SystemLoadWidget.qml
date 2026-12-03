import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.WidgetClickable {
  id: root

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
      glyph: Components.NerdGlyphs.cpu
      color: "#4e9f58"
      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.SystemLoad.cpuPercent < 0 ? "--%" : `${Math.round(Services.SystemLoad.cpuPercent)}%`
      Layout.fillHeight: true
    }

    Text {
      text: "/"
      color: "#585b70"
      font.family: "Monaspace Krypton"
      font.pixelSize: 14
    }

    Components.NerdIcon {
      glyph: Components.NerdGlyphs.memory
      color: "#eba0ac"
      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.SystemLoad.memoryPercent < 0 ? "--G: --%" : `${Services.SystemLoad.memoryUsedGiB.toFixed(1)}G: ${Math.round(Services.SystemLoad.memoryPercent)}%`
      Layout.fillHeight: true
    }
  }
}
