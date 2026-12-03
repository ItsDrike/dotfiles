import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.components as Components

Components.Widget {
  readonly property string title: ToplevelManager.activeToplevel?.title ?? ""
  readonly property int maxTitleLength: 40

  RowLayout {
    Components.NerdIcon {
      visible: !ToplevelManager.activeToplevel
      glyph: Components.NerdGlyphs.monitor
      color: "#cdd6f4"
      Layout.fillHeight: true
    }

    Components.BarText {
      visible: !!ToplevelManager.activeToplevel
      text: title.length > maxTitleLength ? title.slice(0, maxTitleLength - 1) + "…" : title
      Layout.fillHeight: true
    }
  }
}
