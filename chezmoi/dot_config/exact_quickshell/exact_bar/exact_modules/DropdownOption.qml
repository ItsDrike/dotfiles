import QtQuick
import QtQuick.Controls

Button {
  id: root

  property bool active: false
  property string glyph: ""
  implicitHeight: 32
  padding: 8
  hoverEnabled: true
  background: Rectangle {
    radius: 5
    color: root.active ? "#45475a" : root.hovered ? "#313244" : "#181825"
  }
  contentItem: Row {
    spacing: 7
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: root.active ? "●" : "○"
      color: root.enabled ? "#cdd6f4" : "#6c7086"
      font.pixelSize: 11
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.glyph !== ""
      text: root.glyph
      color: "#fab387"
      font.family: "Symbols Nerd Font Mono"
      font.pixelSize: 14
    }
    Text {
      width: Math.max(0, parent.width - x)
      anchors.verticalCenter: parent.verticalCenter
      text: root.text
      elide: Text.ElideRight
      color: root.enabled ? "#cdd6f4" : "#6c7086"
      font.family: "Monaspace Krypton"
      font.pixelSize: 11
    }
  }
}
