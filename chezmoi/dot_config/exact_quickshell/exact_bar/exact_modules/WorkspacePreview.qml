pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick

Item {
  id: previewRoot
  required property Item anchorItem
  required property MouseArea hoverPointer
  required property var workspace
  required property var monitor
  readonly property int windowCount: workspace?.toplevels.values.length ?? 0

  Timer {
    id: hoverDelay
    interval: 500
    running: hoverPointer.containsMouse
    onTriggered: {
      Hyprland.refreshMonitors()
      Hyprland.refreshToplevels()
      preview.visible = true
    }
  }

  PopupWindow {
    id: preview
    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    visible: false
    mask: Region {}
    color: "transparent"
    implicitWidth: 220
    implicitHeight: 165 + (monitorLabel.visible ? 16 : 0)

    Connections {
      target: hoverPointer
      function onContainsMouseChanged(): void {
        if (!hoverPointer.containsMouse)
          preview.visible = false
      }
    }

    Rectangle {
      anchors.fill: parent
      radius: 8
      color: "#1e1e2e"
      border.color: "#585b70"

      Text {
        id: header
        x: 10
        y: 8
        width: parent.width - 20
        horizontalAlignment: Text.AlignHCenter
        text: `${windowCount} ${windowCount === 1 ? "window" : "windows"}${workspace?.hasFullscreen ? "  ·  Fullscreen" : ""}`
        font.family: "Monaspace Krypton"
        font.pixelSize: 12
        color: "#cdd6f4"
      }

      Text {
        id: monitorLabel
        x: 10
        y: 26
        width: parent.width - 20
        visible: Hyprland.monitors.values.length > 1 && !!workspace?.monitor
        text: workspace?.monitor?.name ?? ""
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.family: "Monaspace Krypton"
        font.pixelSize: 12
        color: "#a6adc8"
      }

      Rectangle {
        id: canvas
        x: 10
        y: 32 + (monitorLabel.visible ? 16 : 0)
        width: 200
        height: 123
        color: "#181825"
        radius: 4
        clip: true

        readonly property var monitorInfo: workspace?.monitor?.lastIpcObject ?? monitor?.lastIpcObject
        readonly property real scaleFactor: monitorInfo?.scale || 1
        readonly property bool rotated: [1, 3, 5, 7].includes(monitorInfo?.transform)
        readonly property real logicalWidth: (rotated ? monitorInfo?.height : monitorInfo?.width) / scaleFactor || 1
        readonly property real logicalHeight: (rotated ? monitorInfo?.width : monitorInfo?.height) / scaleFactor || 1
        readonly property real factor: Math.min(width / logicalWidth, height / logicalHeight)
        readonly property real insetX: (width - logicalWidth * factor) / 2
        readonly property real insetY: (height - logicalHeight * factor) / 2

        Item {
          x: canvas.insetX
          y: canvas.insetY
          width: canvas.logicalWidth * canvas.factor
          height: canvas.logicalHeight * canvas.factor
          clip: true

          Repeater {
            model: workspace?.toplevels ?? null
            delegate: Rectangle {
              required property var modelData
              readonly property var info: modelData.lastIpcObject
              visible: info?.mapped && !info?.hidden && info?.at && info?.size
              x: ((info?.at?.[0] ?? 0) - (canvas.monitorInfo?.x ?? 0)) * canvas.factor
              y: ((info?.at?.[1] ?? 0) - (canvas.monitorInfo?.y ?? 0)) * canvas.factor
              width: (info?.size?.[0] ?? 0) * canvas.factor
              height: (info?.size?.[1] ?? 0) * canvas.factor
              readonly property bool fullscreen: info?.fullscreen === 2
              readonly property bool maximized: info?.fullscreen === 1
              z: fullscreen || maximized ? 1 : 0
              color: "#45475a"
              border.color: "#89b4fa"
              border.width: fullscreen || maximized ? 2 : 1
              radius: 2
              clip: true

              readonly property string iconSource: {
                const appClass = info?.class || ""
                const initialClass = info?.initialClass || ""
                const entry = (appClass && DesktopEntries.heuristicLookup(appClass))
                  || (initialClass && DesktopEntries.heuristicLookup(initialClass))
                return (entry?.icon && Quickshell.iconPath(entry.icon, true))
                  || (appClass && Quickshell.iconPath(appClass, true))
                  || (initialClass && Quickshell.iconPath(initialClass, true))
                  || Quickshell.iconPath("application-x-executable", true) || ""
              }

              Repeater {
                model: parent.fullscreen || parent.maximized ? 4 : 0

                Item {
                  id: corner
                  required property int index
                  width: 18
                  height: 18
                  x: index % 2 === 0 ? 3 : parent.width - width - 3
                  y: index < 2 ? 3 : parent.height - height - 3

                  Canvas {
                    anchors.fill: parent
                    onPaint: {
                      const ctx = getContext("2d")
                      ctx.reset()
                      ctx.translate(corner.index % 2 === 0 ? 0 : width, corner.index < 2 ? 0 : height)
                      ctx.scale(corner.index % 2 === 0 ? 1 : -1, corner.index < 2 ? 1 : -1)
                      ctx.strokeStyle = "#89b4fa"
                      ctx.lineWidth = 2
                      ctx.lineCap = "round"
                      ctx.lineJoin = "round"
                      ctx.beginPath()
                      ctx.moveTo(4, 9)
                      ctx.lineTo(4, 4)
                      ctx.lineTo(9, 4)
                      if (corner.parent.fullscreen) {
                        ctx.moveTo(4, 4)
                        ctx.lineTo(12, 12)
                      }
                      ctx.stroke()
                    }

                    Connections {
                      target: corner.parent
                      function onFullscreenChanged(): void { parent.requestPaint() }
                    }
                  }
                }
              }

              Column {
                anchors.centerIn: parent
                width: parent.width - 4
                spacing: windowTitle.visible ? 2 : 0

                IconImage {
                  id: windowIcon
                  anchors.horizontalCenter: parent.horizontalCenter
                  implicitSize: Math.max(0, Math.min(24, parent.width, parent.parent.height - 4 - (windowTitle.visible ? windowTitle.height + parent.spacing : 0)))
                  source: parent.parent.iconSource
                  visible: implicitSize > 0 && status === Image.Ready
                }

                Text {
                  id: windowTitle
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: Math.max(0, parent.width - 8)
                  visible: width >= 18 && parent.parent.height >= 40 && text.length > 0
                  text: parent.parent.info?.title ?? ""
                  elide: Text.ElideRight
                  horizontalAlignment: Text.AlignHCenter
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 9
                  color: "#cdd6f4"
                }
              }
            }
          }
        }

        Text {
          anchors.centerIn: parent
          visible: windowCount === 0
          text: "No windows"
          font.family: "Monaspace Krypton"
          font.pixelSize: 12
          color: "#6c7086"
        }
      }
    }
  }
}
