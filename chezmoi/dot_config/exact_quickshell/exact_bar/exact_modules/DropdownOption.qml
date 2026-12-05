import QtQuick
import QtQuick.Controls

Button {
  id: root

  property bool active: false
  property bool unavailable: false
  property string glyph: ""
  implicitHeight: 32
  padding: 8
  hoverEnabled: true
  ToolTip {
    visible: root.hovered && label.truncated
    delay: 500
    width: Math.min(400, implicitWidth)
    background: Rectangle {
      color: "#313244"
      radius: 5
      border.color: "#585b70"
    }
    contentItem: Text {
      text: root.text
      wrapMode: Text.Wrap
      color: "#cdd6f4"
      font.family: "Monaspace Krypton"
      font.pixelSize: 11
    }
  }
  background: Rectangle {
    radius: 5
    color: root.active ? "#45475a" : root.hovered ? "#313244" : "#181825"
  }
  contentItem: Row {
    spacing: 7
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: root.active ? "●" : "○"
      color: root.enabled && !root.unavailable ? "#cdd6f4" : "#6c7086"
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
      id: label
      width: Math.max(0, parent.width - x)
      anchors.verticalCenter: parent.verticalCenter
      text: root.text
      elide: Text.ElideRight
      color: root.enabled && !root.unavailable ? "#cdd6f4" : "#6c7086"
      font.family: "Monaspace Krypton"
      font.pixelSize: 11
    }
  }
}
