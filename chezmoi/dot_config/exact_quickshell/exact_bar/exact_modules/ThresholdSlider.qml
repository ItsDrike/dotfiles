import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
  id: threshold
  property string label: ""
  property string status: ""
  property alias value: slider.value
  property bool resetVisible: false
  signal moved()
  signal resetRequested()
  Layout.fillWidth: true
  spacing: 4
  Text { Layout.preferredWidth: 38; text: threshold.label; color: threshold.enabled ? "#cdd6f4" : "#7f849c"; font.family: "Monaspace Krypton"; font.pixelSize: 10 }
  Slider {
    id: slider
    Layout.fillWidth: true
    implicitHeight: 32; leftPadding: 8; rightPadding: 8
    from: 0; to: 100; stepSize: 1
    Accessible.name: threshold.label + " percentage"
    onMoved: threshold.moved()
    background: Rectangle {
      x: slider.leftPadding; y: (slider.height - height) / 2
      width: slider.availableWidth; height: 6; radius: 3; color: "#45475a"
      Rectangle { x: slider.mirrored ? slider.visualPosition * parent.width : 0; width: (slider.mirrored ? 1 - slider.visualPosition : slider.visualPosition) * parent.width; height: parent.height; radius: parent.radius; color: slider.enabled ? "#fab387" : "#6c7086" }
    }
    handle: Rectangle {
      x: slider.leftPadding + slider.visualPosition * slider.availableWidth - width / 2
      y: (slider.height - height) / 2
      implicitWidth: 16; implicitHeight: 16; radius: width / 2
      color: slider.enabled ? "#fab387" : "#6c7086"
    }
  }
  Text { Layout.preferredWidth: threshold.resetVisible || threshold.status === "Unset" ? 44 : 85; horizontalAlignment: Text.AlignLeft; text: threshold.status || `${Math.round(slider.value)}%`; color: threshold.resetVisible ? "#fab387" : "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: threshold.resetVisible ? 12 : 10; font.bold: threshold.resetVisible; elide: Text.ElideRight }
  Button {
    opacity: threshold.resetVisible ? 1 : 0
    enabled: threshold.resetVisible
    Layout.preferredWidth: 24; Layout.preferredHeight: 24
    hoverEnabled: true
    Accessible.name: "Reset " + threshold.label + " override"
    background: Rectangle { radius: 4; color: parent.hovered ? "#45475a" : "transparent" }
    contentItem: Text { text: "×"; color: "#a6adc8"; font.pixelSize: 18; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
    onClicked: threshold.resetRequested()
  }
}
