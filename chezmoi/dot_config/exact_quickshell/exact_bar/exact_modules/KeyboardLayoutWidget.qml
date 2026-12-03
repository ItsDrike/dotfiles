import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.Widget {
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
}
