import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.Widget {
  RowLayout {
    spacing: 4

    Components.NerdIcon {
      glyph: Components.NerdGlyphs.cpu
      color: "#a6e3a1"
      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.SystemLoad.cpuPercent < 0 ? "--%" : `${Math.round(Services.SystemLoad.cpuPercent)}%`
      Layout.fillHeight: true
    }

    Components.NerdIcon {
      glyph: Components.NerdGlyphs.memory
      color: "#eba0ac"
      Layout.leftMargin: 6
      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.SystemLoad.memoryPercent < 0 ? "--G: --%" : `${Services.SystemLoad.memoryUsedGiB.toFixed(1)}G: ${Math.round(Services.SystemLoad.memoryPercent)}%`
      Layout.fillHeight: true
    }
  }
}
