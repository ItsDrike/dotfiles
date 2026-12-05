import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
  id: root

  required property Item selector
  required property Item overlayLayer
  property alias content: options.data
  signal closeRequested()

  // mapToItem does not subscribe to changes in the items' ancestor geometry.
  function mappedSelectorPosition() {
    for (const item of [selector, overlayLayer]) {
      for (let ancestor = item; ancestor; ancestor = ancestor.parent) {
        void ancestor.x; void ancestor.y
        void ancestor.width; void ancestor.height
        void ancestor.scale; void ancestor.rotation; void ancestor.transformOrigin
      }
    }
    return selector.mapToItem(overlayLayer, 0, selector.height)
  }
  readonly property point selectorPosition: mappedSelectorPosition()

  parent: overlayLayer
  x: selectorPosition.x
  y: selectorPosition.y
  width: selector.width
  height: Math.max(1, Math.min(options.implicitHeight + 14, 280))
  radius: 6
  color: "#1e1e2e"
  border.color: "#585b70"

  onVisibleChanged: if (visible) menuScroll.forceActiveFocus()
  MouseArea { anchors.fill: parent }
  ScrollView {
    id: menuScroll
    anchors.fill: parent
    anchors.margins: 5
    anchors.bottomMargin: 9
    contentWidth: availableWidth
    contentHeight: options.implicitHeight
    clip: true
    Keys.onEscapePressed: root.closeRequested()

    ColumnLayout {
      id: options
      width: menuScroll.availableWidth
      spacing: 3
    }
  }
}
