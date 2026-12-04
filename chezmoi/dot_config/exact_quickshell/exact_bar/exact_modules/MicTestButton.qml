import QtQuick
import QtQuick.Controls

Button {
  id: control
  property string glyph: ""
  property color foreground: "#cdd6f4"
  implicitHeight: 28
  Accessible.name: text
  background: Rectangle {
    radius: 5
    color: control.enabled && control.hovered ? "#585b70" : "#45475a"
  }
  contentItem: Text {
    text: control.glyph || control.text
    color: control.enabled ? control.foreground : "#6c7086"
    font.family: control.glyph ? "Symbols Nerd Font Mono" : "Monaspace Krypton"
    font.pixelSize: control.glyph ? 13 : 11
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
}
