pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

PopupWindow {
  id: root

  property date displayedMonth: new Date()
  property bool choosingMonth: false
  property int choosingYear: displayedMonth.getFullYear()

  function resetMonth(): void {
    const today = Services.ClockSource.date
    displayedMonth = new Date(today.getFullYear(), today.getMonth(), 1)
    choosingMonth = false
  }

  function changeMonth(offset: int): void {
    displayedMonth = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + offset, 1)
  }

  function focusCalendar(): void {
    content.forceActiveFocus()
  }

  color: "transparent"
  grabFocus: true
  implicitWidth: 296
  implicitHeight: 308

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

    ColumnLayout {
      id: content
      anchors.fill: parent
      anchors.margins: 12
      spacing: 5
      focus: true

      Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape)
          root.visible = false
        else if (event.key === Qt.Key_Left) {
          if (root.choosingMonth) root.choosingYear--
          else root.changeMonth(-1)
        } else if (event.key === Qt.Key_Right) {
          if (root.choosingMonth) root.choosingYear++
          else root.changeMonth(1)
        }
        else if (event.key === Qt.Key_Home)
          root.resetMonth()
        else
          return
        event.accepted = true
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
          model: ["‹", "heading", "›"]
          delegate: Item {
            id: headerItem
            required property string modelData
            readonly property bool heading: modelData === "heading"
            Layout.fillWidth: heading
            Layout.preferredWidth: heading ? 0 : 32
            Layout.preferredHeight: 32

            Rectangle {
              anchors.fill: parent
              radius: 5
              color: !headerItem.heading && headerMouse.containsMouse ? "#313244" : "transparent"
            }
            Text {
              id: headerText
              anchors.centerIn: parent
              anchors.horizontalCenterOffset: headerItem.heading ? 14.5 : 0
              text: headerItem.heading ? (root.choosingMonth ? String(root.choosingYear) : Qt.formatDate(root.displayedMonth, "MMMM yyyy")) : headerItem.modelData
              color: headerItem.heading ? "#cdd6f4" : "#89b4fa"
              font.family: "Monaspace Krypton"
              font.pixelSize: headerItem.heading ? 15 : 24
              font.bold: headerItem.heading
            }
            MouseArea {
              id: headerMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (headerItem.heading) {
                  root.choosingYear = root.displayedMonth.getFullYear()
                  root.choosingMonth = !root.choosingMonth
                } else if (root.choosingMonth) {
                  root.choosingYear += headerItem.modelData === "‹" ? -1 : 1
                } else {
                  root.changeMonth(headerItem.modelData === "‹" ? -1 : 1)
                }
              }
            }

            Item {
              visible: headerItem.heading
              anchors.right: headerText.left
              anchors.rightMargin: 5
              anchors.verticalCenter: parent.verticalCenter
              width: 24
              height: 24

              Rectangle {
                anchors.fill: parent
                radius: 5
                color: todayMouse.containsMouse ? "#313244" : "transparent"
              }
              Components.NerdIcon {
                anchors.centerIn: parent
                glyph: Components.NerdGlyphs.calendar
                color: "#89b4fa"
                iconSize: 14
              }
              Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 3
                anchors.bottomMargin: 3
                width: 5
                height: 5
                radius: 3
                color: "#cba6f7"
              }
              MouseArea {
                id: todayMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.resetMonth()
                ToolTip.visible: containsMouse
                ToolTip.text: "Today"
                ToolTip.delay: 600
              }
            }
          }
        }
      }

      GridLayout {
        visible: root.choosingMonth
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 3
        rowSpacing: 4
        columnSpacing: 4

        Repeater {
          model: 12
          delegate: Rectangle {
            id: monthTile
            required property int index
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 6
            readonly property bool selected: root.choosingYear === root.displayedMonth.getFullYear() && index === root.displayedMonth.getMonth()
            color: selected ? "#45405c" : monthMouse.containsMouse ? "#313244" : "transparent"
            border.color: selected ? "#cba6f7" : "transparent"

            Text {
              anchors.centerIn: parent
              text: Qt.formatDate(new Date(2000, monthTile.index, 1), "MMM")
              color: monthTile.selected ? "#cba6f7" : "#cdd6f4"
              font.family: "Monaspace Krypton"
              font.pixelSize: 13
            }
            MouseArea {
              id: monthMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.displayedMonth = new Date(root.choosingYear, monthTile.index, 1)
                root.choosingMonth = false
              }
            }
          }
        }
      }

      DayOfWeekRow {
        visible: !root.choosingMonth
        locale: Qt.locale()
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        delegate: Text {
          required property string shortName
          text: shortName
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          color: "#a6adc8"
          font.family: "Monaspace Krypton"
          font.pixelSize: 11
        }
      }

      MonthGrid {
        id: grid
        visible: !root.choosingMonth
        month: root.displayedMonth.getMonth()
        year: root.displayedMonth.getFullYear()
        locale: Qt.locale()
        Layout.fillWidth: true
        Layout.fillHeight: true

        delegate: Rectangle {
          required property var model
          readonly property bool today: model.date.getFullYear() === Services.ClockSource.date.getFullYear() && model.date.getMonth() === Services.ClockSource.date.getMonth() && model.date.getDate() === Services.ClockSource.date.getDate()
          color: today ? "#45405c" : "transparent"
          radius: 6
          border.width: today ? 1 : 0
          border.color: "#cba6f7"

          Text {
            anchors.centerIn: parent
            text: parent.model.day
            color: parent.today ? "#cba6f7" : (parent.model.month === grid.month ? "#cdd6f4" : "#585b70")
            font.family: "Monaspace Krypton"
            font.pixelSize: 13
            font.bold: parent.today
          }
        }
      }
    }
  }
}
