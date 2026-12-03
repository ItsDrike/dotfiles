pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

PopupWindow {
  id: root
  property int tab: 0
  property int cpuTab: 0

  function percent(value: real): string { return value < 0 ? "--" : `${Math.round(value)}%` }
  function gib(value: real): string { return value < 0 ? "--" : `${(value / 1048576).toFixed(1)} GiB` }
  function temperatureColor(value: real): color {
    if (value < 0) return "#a6adc8"
    const stops = [[30, 137, 180, 250], [50, 166, 227, 161], [75, 249, 226, 175], [95, 243, 139, 168]]
    for (let i = 1; i < stops.length; i++) {
      if (value <= stops[i][0]) {
        const amount = Math.max(0, (value - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]))
        const a = stops[i - 1], b = stops[i]
        return Qt.rgba((a[1] + (b[1] - a[1]) * amount) / 255, (a[2] + (b[2] - a[2]) * amount) / 255, (a[3] + (b[3] - a[3]) * amount) / 255, 1)
      }
    }
    return "#f38ba8"
  }
  function intensity(value: real): color {
    if (value < 0) return "#45475a"
    if (value < 20) return "#263b32"
    if (value < 40) return "#406e4c"
    if (value < 60) return "#5b9b66"
    if (value < 80) return "#80c889"
    return "#a6e3a1"
  }

  color: "transparent"
  grabFocus: true
  implicitWidth: 360
  implicitHeight: 420

  Rectangle {
    anchors.fill: parent
    radius: 8
    color: "#1e1e2e"
    border.color: "#585b70"

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 14
      spacing: 10
      focus: true
      Keys.onEscapePressed: root.visible = false

      Text {
        text: "SYSTEM LOAD"
        color: "#cdd6f4"
        font.family: "Monaspace Krypton"
        font.pixelSize: 15
        font.bold: true
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: 6
        color: "#181825"
        RowLayout {
          anchors.fill: parent
          anchors.margins: 3
          spacing: 3
          Repeater {
            model: ["CPU", "MEMORY"]
            delegate: Rectangle {
              id: tabButton
              required property int index
              required property string modelData
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: 4
              color: root.tab === index ? "#45475a" : tabMouse.containsMouse ? "#313244" : "transparent"
              Text {
                anchors.centerIn: parent
                text: tabButton.modelData
                color: root.tab === tabButton.index ? "#cdd6f4" : "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
                font.bold: true
              }
              MouseArea {
                id: tabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.tab = tabButton.index
              }
            }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        Text {
          text: root.tab === 0 ? "CPU utilization" : "Memory used"
          color: "#a6adc8"
          font.family: "Monaspace Krypton"
          font.pixelSize: 12
        }
        Item { Layout.fillWidth: true }
        Text {
          text: root.percent(root.tab === 0 ? Services.SystemLoad.cpuPercent : Services.SystemLoad.memoryPercent)
          color: root.tab === 0 ? "#a6e3a1" : "#f2a6b3"
          font.family: "Monaspace Krypton"
          font.pixelSize: 20
          font.bold: true
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 6
        radius: 3
        color: "#313244"
        Rectangle {
          width: parent.width * Math.max(0, Math.min(100, root.tab === 0 ? Services.SystemLoad.cpuPercent : Services.SystemLoad.memoryPercent)) / 100
          height: parent.height
          radius: 3
          color: root.tab === 0 ? "#a6e3a1" : "#f2a6b3"
        }
      }

      RowLayout {
        visible: root.tab === 0
        Layout.fillWidth: true
        spacing: 10

        Repeater {
          model: [
            { label: "FREQUENCY", value: Services.SystemLoad.frequencyMHz < 0 ? "--" : (Services.SystemLoad.frequencyMHz / 1000).toFixed(2), unit: "GHz", accent: "#89b4fa" },
            { label: "TEMPERATURE", value: Services.SystemLoad.temperatureC < 0 ? "--" : Services.SystemLoad.temperatureC.toFixed(1), unit: "°C", accent: root.temperatureColor(Services.SystemLoad.temperatureC) }
          ]
          delegate: Rectangle {
            id: metric
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            radius: 7
            color: "#29293e"

            Column {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: 10
              spacing: 3
              Row {
                spacing: 5
                Components.NerdIcon {
                  visible: metric.modelData.label === "TEMPERATURE"
                  glyph: Services.SystemLoad.temperatureC >= 90 ? Components.NerdGlyphs.fire : (Services.SystemLoad.temperatureC >= 0 && Services.SystemLoad.temperatureC <= 30 ? Components.NerdGlyphs.snowflake : Components.NerdGlyphs.thermometer)
                  color: metric.modelData.accent
                  iconSize: 11
                  height: 12
                }
                Text {
                  text: metric.modelData.label
                  color: metric.modelData.accent
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 10
                  font.bold: true
                }
              }
              Row {
                spacing: 4
                Text {
                  text: metric.modelData.value
                  color: metric.modelData.label === "TEMPERATURE" ? metric.modelData.accent : "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 18
                  font.bold: true
                }
                Text {
                  anchors.baseline: parent.children[0].baseline
                  text: metric.modelData.unit
                  color: "#a6adc8"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 11
                }
              }
            }
            Rectangle {
              visible: metric.modelData.label === "TEMPERATURE"
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.margins: 6
              height: 3
              radius: 2
              color: "#45475a"
              Rectangle {
                width: parent.width * Math.max(0, Math.min(1, Services.SystemLoad.temperatureC / 100))
                height: parent.height
                radius: 2
                color: metric.modelData.accent
              }
            }
          }
        }
      }
      RowLayout {
        visible: root.tab === 0
        Layout.fillWidth: true
        spacing: 8

        Text {
          text: "Load average"
          color: "#a6adc8"
          font.family: "Monaspace Krypton"
          font.pixelSize: 11
          Layout.fillWidth: true
        }
        Repeater {
          model: ["1m", "5m", "15m"]
          delegate: Column {
            required property int index
            required property string modelData
            readonly property var values: Services.SystemLoad.loadAverage.split(/\s+/)
            Layout.preferredWidth: 48
            spacing: 2
            Text {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: parent.values[parent.index] ?? "--"
              color: "#cdd6f4"
              font.family: "Monaspace Krypton"
              font.pixelSize: 12
            }
            Text {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: parent.modelData
              color: "#7f849c"
              font.family: "Monaspace Krypton"
              font.pixelSize: 10
            }
          }
        }
      }
      RowLayout {
        visible: root.tab === 0
        Layout.fillWidth: true
        spacing: 4
        Repeater {
          model: ["Threads", "Details"]
          delegate: Rectangle {
            id: cpuTabButton
            required property int index
            required property string modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 25
            radius: 4
            color: root.cpuTab === index ? "#45475a" : cpuTabMouse.containsMouse ? "#313244" : "#181825"
            Text {
              anchors.centerIn: parent
              text: cpuTabButton.modelData
              color: root.cpuTab === cpuTabButton.index ? "#cdd6f4" : "#a6adc8"
              font.family: "Monaspace Krypton"
              font.pixelSize: 10
              font.bold: true
            }
            MouseArea {
              id: cpuTabMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.cpuTab = cpuTabButton.index
            }
          }
        }
      }

      Item {
        id: gridArea
        visible: root.tab === 0 && root.cpuTab === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        property int count: Services.SystemLoad.cores.length
        property int targetColumns: Math.max(1, Math.ceil(Math.sqrt(count * width / Math.max(1, height))))
        property int rows: Math.max(1, Math.ceil(count / targetColumns))
        property int columns: Math.max(1, Math.ceil(count / rows))
        property real cell: Math.max(0, Math.min(count <= 10 ? 80 : 40, (width - (columns - 1) * 4) / columns, (height - (rows - 1) * 4) / rows))
        Grid {
          anchors.centerIn: parent
          columns: gridArea.columns
          spacing: 4
          Repeater {
            model: Services.SystemLoad.cores
            delegate: Rectangle {
              id: coreTile
              required property var modelData
              width: gridArea.cell
              height: width
              radius: 2
              color: root.intensity(modelData.percent)
              Column {
                anchors.centerIn: parent
                visible: coreTile.width >= 15
                spacing: 2
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: coreTile.width >= 55 ? `CPU ${coreTile.modelData.id}` : coreTile.modelData.id
                  color: coreTile.modelData.percent >= 60 ? "#1e1e2e" : "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: Math.max(7, Math.min(12, coreTile.width * 0.4))
                }
                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  visible: coreTile.width >= 55
                  text: root.percent(coreTile.modelData.percent)
                  color: coreTile.modelData.percent >= 60 ? "#1e1e2e" : "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 12
                  font.bold: true
                }
              }
              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                ToolTip.visible: containsMouse
                ToolTip.delay: 400
                ToolTip.text: `CPU ${coreTile.modelData.id}: ${root.percent(coreTile.modelData.percent)}`
              }
            }
          }
          Repeater {
            model: gridArea.count > 0 ? gridArea.rows * gridArea.columns - gridArea.count : 0
            delegate: Rectangle {
              width: gridArea.cell
              height: width
              radius: 2
              color: "transparent"
              border.width: 1
              border.color: "#45475a"
              Canvas {
                anchors.fill: parent
                anchors.margins: 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                  const ctx = getContext("2d")
                  ctx.reset()
                  ctx.strokeStyle = "#45475a"
                  ctx.lineWidth = 1
                  for (let x = -height; x < width; x += 8) {
                    ctx.moveTo(x, height)
                    ctx.lineTo(x + height, 0)
                  }
                  ctx.stroke()
                }
              }
            }
          }
        }
      }

      ScrollView {
        visible: root.tab === 0 && root.cpuTab === 1
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        clip: true
        ColumnLayout {
          width: parent.width
          spacing: 5
          Text {
            Layout.fillWidth: true
            text: Services.SystemLoad.cpuDetails.model || "Model unavailable"
            wrapMode: Text.Wrap
            color: "#cdd6f4"
            font.family: "Monaspace Krypton"
            font.pixelSize: 11
            font.bold: true
          }
          Repeater {
            model: [
              { label: "Architecture", value: Services.SystemLoad.cpuDetails.architecture || "--" },
              { label: "Physical cores (online)", value: Services.SystemLoad.cpuTopology.cores < 0 ? "--" : Services.SystemLoad.cpuTopology.cores },
              ...(Services.SystemLoad.cpuTopology.performance < 0 ? [] : [
                { label: "P/E cores (online)", value: `${Services.SystemLoad.cpuTopology.performance} / ${Services.SystemLoad.cpuTopology.efficiency}` }
              ]),
              { label: "Logical CPUs online", value: Services.SystemLoad.cpuTopology.online < 0 ? "--" : Services.SystemLoad.cpuTopology.online },
              { label: "Reported peak", value: Services.SystemLoad.cpuDetails.peakGHz < 0 ? "--" : `${Services.SystemLoad.cpuDetails.peakGHz.toFixed(2)} GHz` }
            ]
            delegate: RowLayout {
              required property var modelData
              Layout.fillWidth: true
              Text {
                text: parent.modelData.label
                Layout.fillWidth: true
                color: "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 10
              }
              Text {
                text: parent.modelData.value
                color: "#cdd6f4"
                font.family: "Monaspace Krypton"
                font.pixelSize: 10
              }
            }
          }
        }
      }

      ColumnLayout {
        visible: root.tab === 1
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8
        Repeater {
          model: [
            { label: "Used", value: root.gib(Services.SystemLoad.memory.used), color: "#f2a6b3" },
            { label: "Total", value: root.gib(Services.SystemLoad.memory.total), color: "#89b4fa" },
            { label: "Available", value: root.gib(Services.SystemLoad.memory.available), color: "#a6e3a1" },
            { label: "Cache", value: root.gib(Services.SystemLoad.memory.cache), color: "#f9e2af" }
          ]
          delegate: Rectangle {
            id: memoryRow
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 5
            color: "#313244"
            Rectangle {
              width: 3
              height: parent.height - 16
              anchors.left: parent.left
              anchors.leftMargin: 6
              anchors.verticalCenter: parent.verticalCenter
              radius: 2
              color: memoryRow.modelData.color
            }
            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 16
              anchors.rightMargin: 10
              Text {
                text: memoryRow.modelData.label
                color: "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 12
                Layout.fillWidth: true
              }
              Text {
                text: memoryRow.modelData.value
                color: "#cdd6f4"
                font.family: "Monaspace Krypton"
                font.pixelSize: 12
              }
            }
          }
        }
        RowLayout {
          Layout.fillWidth: true
          Text {
            text: "SWAP"
            color: "#cba6f7"
            font.family: "Monaspace Krypton"
            font.pixelSize: 11
            font.bold: true
            Layout.fillWidth: true
          }
          Text {
            text: `${root.gib(Services.SystemLoad.memory.swapUsed)} / ${root.gib(Services.SystemLoad.memory.swapTotal)}`
            color: "#cdd6f4"
            font.family: "Monaspace Krypton"
            font.pixelSize: 11
          }
        }
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 8
          radius: 4
          color: "#313244"
          Rectangle {
            height: parent.height
            width: parent.width * (Services.SystemLoad.memory.swapTotal > 0 ? Math.max(0, Math.min(1, Services.SystemLoad.memory.swapUsed / Services.SystemLoad.memory.swapTotal)) : 0)
            radius: 4
            color: "#cba6f7"
          }
        }
        Item { Layout.fillHeight: true }
      }
    }
  }
}
