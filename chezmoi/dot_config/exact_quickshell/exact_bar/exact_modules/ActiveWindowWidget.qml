import Quickshell.Hyprland
import QtQuick
import qs.components as Components

Components.Widget {
  readonly property string title: Hyprland.activeToplevel?.title ?? ""
  readonly property int maxTitleLength: 40

  Components.BarText {
    text: title.length > maxTitleLength ? title.slice(0, maxTitleLength - 1) + "…" : title
  }
}
