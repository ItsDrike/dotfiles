pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PopupWindow {
  id: root

  required property QsMenuHandle menu

  function open(): void {
    pages.clear()
    pages.push(page, { handle: menu, nested: false })
    visible = true
    listFocus.forceActiveFocus()
  }

  color: "transparent"
  grabFocus: true
  implicitWidth: Math.min(280, Math.max(96, (pages.currentItem?.implicitWidth ?? 84) + 12))
  implicitHeight: Math.min(500, pages.currentItem ? pages.currentItem.implicitHeight + 12 : 12)
  onVisibleChanged: {
    if (!visible)
      pages.clear()
  }

  Rectangle {
    anchors.fill: parent
    radius: 8
    color: "#1e1e2e"
    border.color: "#585b70"

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      hoverEnabled: true
      cursorShape: Qt.ArrowCursor
    }

    Item {
      id: listFocus
      anchors.fill: parent
      anchors.margins: 6
      focus: true

      Keys.onPressed: event => {
        const list = pages.currentItem?.list
        if (!list)
          return
        if (event.key === Qt.Key_Escape) {
          root.visible = false
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
          if (pages.depth > 1)
            pages.pop()
          else
            root.visible = false
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
          const direction = event.key === Qt.Key_Down ? 1 : -1
          for (let i = 0; i < list.count; i++) {
            list.keyboardIndex = list.keyboardIndex < 0 ? (direction > 0 ? 0 : list.count - 1) : (list.keyboardIndex + direction + list.count) % list.count
            const entry = list.model[list.keyboardIndex]
            if (entry.enabled && !entry.isSeparator) {
              list.positionViewAtIndex(list.keyboardIndex, ListView.Contain)
              break
            }
          }
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right || event.key === Qt.Key_Space) {
          const entry = list.model[list.keyboardIndex]
          if (entry && entry.enabled && !entry.isSeparator)
            root.select(entry)
        } else {
          return
        }
        event.accepted = true
      }

      StackView {
        id: pages
        anchors.fill: parent
        pushEnter: Transition {}
        pushExit: Transition {}
        popEnter: Transition {}
        popExit: Transition {}
      }
    }
  }

  function select(entry: QsMenuEntry): void {
    if (entry.hasChildren) {
      pages.push(page, { handle: entry, nested: true })
    } else {
      entry.triggered()
      root.visible = false
    }
  }

  Component {
    id: page

    Item {
      id: pageItem
      required property QsMenuHandle handle
      required property bool nested
      readonly property alias list: entries
      readonly property var menuEntries: opener.children.values.filter((entry, index, values) => !entry.isSeparator || (index > 0 && !values[index - 1].isSeparator && values.slice(index + 1).some(next => !next.isSeparator)))
      readonly property int entriesHeight: menuEntries.reduce((height, entry) => height + (entry.isSeparator ? 9 : 32), 0)
      readonly property bool hasChecks: menuEntries.some(entry => entry.buttonType !== QsMenuButtonType.None)
      readonly property bool hasIcons: menuEntries.some(entry => entry.icon !== "")
      readonly property bool hasSubmenus: menuEntries.some(entry => entry.hasChildren)
      implicitWidth: Math.max(labelWidths.implicitWidth + 28 + (hasChecks ? 22 : 0) + (hasIcons ? 22 : 0) + (hasSubmenus ? 22 : 0), nested ? backLabel.implicitWidth + 20 : 0)
      implicitHeight: Math.min(488, entriesHeight + (nested ? 32 : 0))

      // Measure every entry, including those outside the ListView viewport.
      Column {
        id: labelWidths
        x: -10000
        opacity: 0
        Repeater {
          model: pageItem.menuEntries
          Text {
            required property QsMenuEntry modelData
            text: modelData.isSeparator ? "" : modelData.text.replace(/&(?=&)/g, "\u0000").replace(/&/g, "").replace(/\u0000/g, "&")
            font.family: "Monaspace Krypton"
            font.pixelSize: 14
            textFormat: Text.PlainText
          }
        }
      }

      QsMenuOpener {
        id: opener
        menu: pageItem.handle
      }

      Rectangle {
        id: back
        visible: pageItem.nested
        width: parent.width
        height: visible ? 32 : 0
        radius: 4
        color: backMouse.containsMouse ? "#d91e1e50" : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
        Text {
          id: backLabel
          anchors.verticalCenter: parent.verticalCenter
          x: 10
          text: "‹  Back"
          color: "#cdd6f4"
          font.family: "Monaspace Krypton"
          font.pixelSize: 14
        }
        MouseArea {
          id: backMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: pages.pop()
        }
      }

      ListView {
        id: entries
        anchors.top: back.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        model: pageItem.menuEntries
        // ListView can select index 0 when its model is populated asynchronously.
        property int keyboardIndex: -1
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
          policy: pageItem.entriesHeight > entries.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
          contentItem: Rectangle {
            implicitWidth: 4
            radius: 2
            color: "#6c7086"
          }
        }

        delegate: Rectangle {
          id: row
          required property QsMenuEntry modelData
          required property int index
          width: entries.width
          height: modelData.isSeparator ? 9 : 32
          radius: 4
          color: !modelData.isSeparator && modelData.enabled && (entries.keyboardIndex >= 0 ? entries.keyboardIndex === index : mouse.containsMouse) ? "#d91e1e50" : "transparent"
          Behavior on color { ColorAnimation { duration: 150 } }

          Rectangle {
            visible: row.modelData.isSeparator
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 8
            height: 1
            color: "#585b70"
          }

          RowLayout {
            visible: !row.modelData.isSeparator
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6
            opacity: row.modelData.enabled ? 1 : 0.45

            Text {
              visible: pageItem.hasChecks
              Layout.preferredWidth: 16
              horizontalAlignment: Text.AlignHCenter
              color: "#cdd6f4"
              text: row.modelData.buttonType === QsMenuButtonType.None ? "" : row.modelData.checkState === Qt.Unchecked ? (row.modelData.buttonType === QsMenuButtonType.RadioButton ? "○" : "□") : (row.modelData.buttonType === QsMenuButtonType.RadioButton ? "●" : "✓")
            }
            Item {
              visible: pageItem.hasIcons
              Layout.preferredWidth: 16
              Layout.preferredHeight: 16
              IconImage {
                visible: row.modelData.icon !== ""
                implicitSize: 16
                source: row.modelData.icon
              }
            }
            Text {
              Layout.fillWidth: true
              text: row.modelData.text.replace(/&(?=&)/g, "\u0000").replace(/&/g, "").replace(/\u0000/g, "&")
              color: "#cdd6f4"
              font.family: "Monaspace Krypton"
              font.pixelSize: 14
              elide: Text.ElideRight
              textFormat: Text.PlainText
            }
            Text {
              visible: pageItem.hasSubmenus
              Layout.preferredWidth: 16
              text: row.modelData.hasChildren ? "›" : ""
              color: "#cdd6f4"
            }
          }
          MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: row.modelData.enabled && !row.modelData.isSeparator
            hoverEnabled: true
            // MouseArea.enabled disables input, not its Item cursor.
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: entries.keyboardIndex = -1
            onClicked: root.select(row.modelData)
          }
        }
      }
    }
  }
}
