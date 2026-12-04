pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components as Components
import "AudioBoost.js" as AudioBoost

PopupWindow {
  id: root

  required property var boostCap
  required property var setBoostCap
  required property bool boostReady
  property var boostSection: null

  function deviceGlyph(node): string {
    if (!node) return ""
    const props = node.properties || {}
    const form = (props["device.form-factor"] || "").toLowerCase()
    const icon = (props["device.icon-name"] || "").toLowerCase()
    if (form === "headphone" || form === "headphones" || form === "headset" || icon.includes("headphone") || icon.includes("headset"))
      return Components.NerdGlyphs.headphones
    if (props["device.api"] === "bluez5" || (node.name || "").startsWith("bluez_"))
      return Components.NerdGlyphs.bluetooth
    return node.isSink ? Components.NerdGlyphs.audioDevice : Components.NerdGlyphs.microphone
  }

  onVisibleChanged: {
    if (!visible) boostSection = null
  }

  color: "transparent"
  grabFocus: true
  implicitWidth: 380
  implicitHeight: 450

  PwObjectTracker {
    objects: Pipewire.nodes.values
  }

  Rectangle {
    anchors.fill: parent
    radius: 8
    color: "#1e1e2e"
    border.color: "#585b70"

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 14
      spacing: 10
      enabled: !boostOverlay.visible
      focus: true
      Keys.onEscapePressed: root.visible = false

      Text {
        text: "AUDIO DEVICES"
        color: "#cdd6f4"
        font.family: "Monaspace Krypton"
        font.pixelSize: 15
        font.bold: true
      }

      ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
          width: parent.width
          spacing: 12

          Repeater {
            model: ["OUTPUT", "INPUT"]
            delegate: ColumnLayout {
              id: section
              required property int index
              required property string modelData
              readonly property bool sink: index === 0
              property bool expanded: false
              readonly property var current: sink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
              property bool previewEnabled: false
              property string captureTarget: ""
              property bool captureFailed: false
              property real capturePeak: 0
              property real captureWindowPeak: 0
              property real captureDisplayedPeak: 0
              readonly property bool captureActive: !sink && !automaticInput && previewEnabled
              readonly property bool meterEnabled: captureActive ? captureProcess.running && !captureFailed : peakMonitor.enabled
              readonly property real meterPeak: captureActive ? capturePeak : peakMonitor.peak
              readonly property real meterDisplayedPeak: captureActive ? captureDisplayedPeak : peakMonitor.displayedPeak
              // Only clearly identified ALSA inputs are safe to preview automatically.
              readonly property bool automaticInput: current?.properties?.["device.api"] === "alsa"
                && (current?.name || "").startsWith("alsa_input.")
              onCurrentChanged: {
                if (current && current.name !== captureTarget) previewEnabled = false
                if (root.boostSection === section) root.boostSection = null
              }
              Connections {
                target: root
                function onVisibleChanged() {
                  if (!root.visible) section.previewEnabled = false
                }
              }
              Layout.fillWidth: true
              spacing: 6

              PwNodePeakMonitor {
                id: peakMonitor
                node: section.current
                enabled: root.visible && !!section.current?.ready && !!section.current?.audio
                  && (section.sink || section.automaticInput)
                property real windowPeak: 0
                property real displayedPeak: 0
                onPeakChanged: windowPeak = Math.max(windowPeak, peak)
                onEnabledChanged: {
                  windowPeak = 0
                  displayedPeak = 0
                }
                onNodeChanged: {
                  windowPeak = 0
                  displayedPeak = 0
                }
              }

              Process {
                id: captureProcess
                running: root.visible && section.captureActive && section.captureTarget !== "" && !section.captureFailed
                command: ["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostats", "-f", "pulse", "-i", section.captureTarget,
                  "-af", "aresample=48000,asetnsamples=n=4800:p=0,astats=metadata=1:reset=1:measure_perchannel=none:measure_overall=Peak_level,ametadata=mode=print:key=lavfi.astats.Overall.Peak_level:file='pipe\\:1':direct=1", "-f", "null", "-"]
                stdout: SplitParser {
                  onRead: data => {
                    const prefix = "lavfi.astats.Overall.Peak_level="
                    if (!data.startsWith(prefix)) return
                    const db = Number(data.substring(prefix.length))
                    section.capturePeak = Number.isFinite(db) ? Math.pow(10, db / 20) : 0
                    section.captureWindowPeak = Math.max(section.captureWindowPeak, section.capturePeak)
                  }
                }
                onExited: {
                  if (root.visible && section.captureActive) section.captureFailed = true
                }
                onRunningChanged: {
                  if (!running) {
                    section.capturePeak = 0
                    section.captureWindowPeak = 0
                    section.captureDisplayedPeak = 0
                  }
                }
              }

              Timer {
                interval: 500
                repeat: true
                running: section.meterEnabled
                onTriggered: {
                  peakMonitor.displayedPeak = peakMonitor.windowPeak
                  peakMonitor.windowPeak = peakMonitor.peak
                  section.captureDisplayedPeak = section.captureWindowPeak
                  section.captureWindowPeak = section.capturePeak
                }
              }

              Text {
                text: section.modelData
                color: "#fab387"
                font.family: "Monaspace Krypton"
                font.pixelSize: 12
                font.bold: true
              }
              Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: 5
                color: selectorMouse.containsMouse ? "#45475a" : "#313244"

                Text {
                  id: currentDeviceIcon
                  anchors.left: parent.left
                  anchors.leftMargin: 9
                  anchors.verticalCenter: parent.verticalCenter
                  text: root.deviceGlyph(section.current)
                  color: "#fab387"
                  font.family: "Symbols Nerd Font Mono"
                  font.pixelSize: 14
                }
                Text {
                  anchors.left: currentDeviceIcon.right
                  anchors.right: arrow.left
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: 8
                  anchors.rightMargin: 6
                  text: section.current?.description || section.current?.name || "No default device"
                  color: "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  id: arrow
                  anchors.right: parent.right
                  anchors.rightMargin: 9
                  anchors.verticalCenter: parent.verticalCenter
                  text: section.expanded ? "▲" : "▼"
                  color: "#fab387"
                  font.pixelSize: 10
                }
                MouseArea {
                  id: selectorMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: section.expanded = !section.expanded
                }
              }
              RowLayout {
                Layout.fillWidth: true
                enabled: !!section.current?.ready && !!section.current?.audio

                Button {
                  id: muteButton
                  Layout.preferredWidth: 32
                  Layout.preferredHeight: 32
                  padding: 0
                  hoverEnabled: true
                  Accessible.name: section.current?.audio?.muted ? "Unmute" : "Mute"
                  ToolTip.visible: hovered
                  ToolTip.text: Accessible.name
                  background: Rectangle {
                    radius: 5
                    color: muteButton.hovered ? "#45475a" : "#313244"
                  }
                  contentItem: Text {
                    text: section.sink
                      ? (section.current?.audio?.muted ? Components.NerdGlyphs.speakerMuted
                        : Math.round((section.current?.audio?.volume ?? 0) * 100) > 100 ? Components.NerdGlyphs.speakerBoost
                        : (section.current?.audio?.volume ?? 0) < 0.25 ? Components.NerdGlyphs.speakerQuiet
                        : (section.current?.audio?.volume ?? 0) < 0.55 ? Components.NerdGlyphs.speakerLow
                        : (section.current?.audio?.volume ?? 0) < 0.85 ? Components.NerdGlyphs.speakerMedium
                        : Components.NerdGlyphs.speakerHigh)
                      : (section.current?.audio?.muted ? Components.NerdGlyphs.microphoneMuted : Components.NerdGlyphs.microphone)
                    color: !muteButton.enabled ? "#6c7086" : section.sink && !section.current?.audio?.muted && (section.current?.audio?.volume ?? 0) > 1 ? "#f38ba8" : "#fab387"
                    font.family: "Symbols Nerd Font Mono"
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                  }
                  onClicked: {
                    if (section.current?.audio)
                      section.current.audio.muted = !section.current.audio.muted
                  }
                }
                Slider {
                  id: volumeSlider
                  Layout.fillWidth: true
                  implicitHeight: 32
                  leftPadding: 8
                  rightPadding: 8
                  from: 0
                  to: Math.max(root.boostCap(section.current), section.current?.audio?.volume ?? 0)
                  value: section.current?.audio?.volume ?? 0
                  Accessible.name: section.sink ? "Output volume" : "Input volume"
                  background: Rectangle {
                    x: volumeSlider.leftPadding
                    y: (volumeSlider.height - height) / 2
                    width: volumeSlider.availableWidth
                    height: 6
                    radius: height / 2
                    color: "#45475a"

                    Rectangle {
                      x: volumeSlider.mirrored ? volumeSlider.visualPosition * parent.width : 0
                      width: volumeSlider.mirrored ? (1 - volumeSlider.visualPosition) * parent.width : volumeSlider.visualPosition * parent.width
                      height: parent.height
                      radius: parent.radius
                      color: !volumeSlider.enabled || section.current?.audio?.muted ? "#6c7086" : "#fab387"
                    }
                    Rectangle {
                      readonly property real threshold: parent.width / volumeSlider.to
                      readonly property real boostedWidth: parent.width * Math.max(0, volumeSlider.value - 1) / volumeSlider.to
                      x: volumeSlider.mirrored ? parent.width - threshold - width : threshold
                      width: boostedWidth
                      height: parent.height
                      color: !volumeSlider.enabled || section.current?.audio?.muted ? "#585b70" : "#f38ba8"
                    }
                    Rectangle {
                      visible: volumeSlider.to > 1
                      x: (volumeSlider.mirrored ? parent.width * (1 - 1 / volumeSlider.to) : parent.width / volumeSlider.to) - width / 2
                      width: 2
                      height: parent.height
                      color: "#1e1e2e"
                    }
                  }
                  handle: Rectangle {
                    x: volumeSlider.leftPadding + volumeSlider.visualPosition * volumeSlider.availableWidth - width / 2
                    y: (volumeSlider.height - height) / 2
                    implicitWidth: 16
                    implicitHeight: 16
                    radius: width / 2
                    color: !volumeSlider.enabled || section.current?.audio?.muted ? "#6c7086" : "#fab387"
                  }
                  onMoved: {
                    if (section.current?.audio) {
                      section.current.audio.volume = AudioBoost.limit(section.current.audio.volume, value, root.boostCap(section.current))
                      section.current.audio.muted = false
                    }
                  }
                }
                Text {
                  text: section.current?.audio ? `${Math.round(section.current.audio.volume * 100)}%` : "--%"
                  color: "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 11
                }
                Button {
                  id: boostButton
                  Layout.preferredWidth: 32
                  Layout.preferredHeight: 32
                  padding: 0
                  enabled: root.boostReady && !!section.current?.ready && !!section.current?.audio && !!AudioBoost.key(section.current)
                  Accessible.name: section.sink ? "Output device settings" : "Input device settings"
                  ToolTip.visible: hovered
                  ToolTip.text: Accessible.name
                  background: Rectangle {
                    radius: 5
                    color: boostButton.hovered ? "#45475a" : "transparent"
                  }
                  contentItem: Text {
                    text: "⚙"
                    color: boostButton.enabled ? "#a6adc8" : "#6c7086"
                    font.pixelSize: 16
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                  }
                  onClicked: {
                    root.boostSection = section
                    boostSlider.forceActiveFocus()
                  }
                }
              }
              CheckBox {
                id: previewCheck
                visible: !section.sink && !!section.current && !section.automaticInput
                Layout.fillWidth: true
                checked: section.previewEnabled
                onToggled: {
                  section.captureFailed = false
                  section.captureTarget = checked ? (section.current?.name || "") : ""
                  section.previewEnabled = checked
                }
                text: "Enable mic preview (may switch Bluetooth profiles and impair audio)"
                spacing: 8
                indicator: Rectangle {
                  implicitWidth: 15
                  implicitHeight: 15
                  x: previewCheck.leftPadding
                  y: (previewCheck.height - height) / 2
                  radius: 3
                  color: previewCheck.checked ? "#a6e3a1" : "#181825"
                  border.color: previewCheck.checked ? "#a6e3a1" : "#6c7086"
                  Text {
                    anchors.centerIn: parent
                    text: "✓"
                    visible: previewCheck.checked
                    color: "#1e1e2e"
                    font.pixelSize: 12
                    font.bold: true
                  }
                }
                contentItem: Text {
                  leftPadding: previewCheck.indicator.width + previewCheck.spacing
                  text: previewCheck.text
                  wrapMode: Text.Wrap
                  color: "#f9e2af"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 10
                }
              }
              RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                  Layout.fillWidth: true
                  implicitHeight: 3
                  radius: height / 2
                  color: "#45475a"

                  Rectangle {
                    width: parent.width * (section.meterEnabled ? Math.max(0, Math.min(1, section.meterPeak)) : 0)
                    height: parent.height
                    radius: parent.radius
                    color: section.sink ? "#89b4fa" : "#a6e3a1"
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
                  }
                }
                Text {
                  Layout.preferredWidth: 58
                  horizontalAlignment: Text.AlignRight
                  text: section.captureFailed ? "Error" : !section.meterEnabled ? "-- dB" : section.meterDisplayedPeak <= 0 ? "−∞ dB" : `${Math.round(20 * Math.log10(section.meterDisplayedPeak))} dB`
                  color: "#a6adc8"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 10
                }
              }
              ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(deviceList.implicitHeight, 128)
                visible: section.expanded
                clip: true
                contentWidth: availableWidth

                ColumnLayout {
                  id: deviceList
                  width: parent.width
                  spacing: 3

                  Repeater {
                    model: Pipewire.nodes
                    delegate: Rectangle {
                      id: device
                      required property var modelData
                      readonly property var node: modelData
                      readonly property bool available: !!node?.ready && !!node?.audio && !node.isStream && node.isSink === section.sink
                      visible: available
                      Layout.fillWidth: true
                      Layout.preferredHeight: visible ? 32 : 0
                      radius: 5
                      color: node === section.current ? "#45475a" : deviceMouse.containsMouse ? "#313244" : "#181825"

                      Text {
                        id: selectionMark
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        text: device.node === section.current ? "●" : "○"
                        color: "#cdd6f4"
                        font.pixelSize: 11
                      }
                      Text {
                        id: deviceIcon
                        anchors.left: selectionMark.right
                        anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.deviceGlyph(device.node)
                        color: "#fab387"
                        font.family: "Symbols Nerd Font Mono"
                        font.pixelSize: 14
                      }
                      Text {
                        anchors.left: deviceIcon.right
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 8
                        anchors.rightMargin: 9
                        text: device.node?.description || device.node?.name || "Unknown device"
                        elide: Text.ElideRight
                        color: "#cdd6f4"
                        font.family: "Monaspace Krypton"
                        font.pixelSize: 11
                      }
                      MouseArea {
                        id: deviceMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          if (!device.available) return
                          if (section.sink)
                            Pipewire.preferredDefaultAudioSink = device.node
                          else
                            Pipewire.preferredDefaultAudioSource = device.node
                          section.expanded = false
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    Rectangle {
      id: boostOverlay
      anchors.fill: parent
      radius: 8
      visible: root.boostSection !== null
      color: "#bb11111b"
      z: 1

      MouseArea { anchors.fill: parent }

      Rectangle {
        anchors.centerIn: parent
        width: parent.width - 48
        height: boostContents.implicitHeight + 24
        radius: 8
        color: "#313244"
        border.color: "#585b70"

        ColumnLayout {
          id: boostContents
          anchors.fill: parent
          anchors.margins: 12
          spacing: 6

          RowLayout {
            Layout.fillWidth: true
            Text {
              Layout.fillWidth: true
              text: root.boostSection?.sink ? "OUTPUT DEVICE SETTINGS" : "INPUT DEVICE SETTINGS"
              color: "#fab387"
              font.family: "Monospace Krypton"
              font.pixelSize: 12
              font.bold: true
            }
            Button {
              id: closeSettings
              Layout.preferredWidth: 24
              Layout.preferredHeight: 24
              padding: 0
              Accessible.name: "Close device settings"
              Keys.onEscapePressed: root.boostSection = null
              background: Rectangle {
                radius: 5
                color: closeSettings.hovered ? "#585b70" : "transparent"
              }
              contentItem: Text {
                text: "×"
                color: "#cdd6f4"
                font.pixelSize: 18
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
              }
              onClicked: root.boostSection = null
            }
          }
          Text {
            Layout.topMargin: 6
            text: "Max volume override"
            color: "#cdd6f4"
            font.family: "Monaspace Krypton"
            font.pixelSize: 13
            font.bold: true
          }
          Text {
            Layout.fillWidth: true
            text: root.boostSection ? `${Math.round(root.boostCap(root.boostSection.current) * 100)}%` : "--%"
            color: "#cdd6f4"
            font.family: "Monospace Krypton"
            font.pixelSize: 18
            horizontalAlignment: Text.AlignHCenter
          }
          Slider {
            id: boostSlider
            Layout.fillWidth: true
            implicitHeight: 32
            leftPadding: 8
            rightPadding: 8
            from: 0
            to: 16
            stepSize: 1
            snapMode: Slider.SnapAlways
            enabled: root.boostReady && !!root.boostSection?.current?.ready && !!root.boostSection?.current?.audio && !!AudioBoost.key(root.boostSection?.current)
            value: {
              const percent = root.boostSection ? root.boostCap(root.boostSection.current) * 100 : 100
              return Math.max(0, Math.min(16, Math.round((percent - 100) / 25)))
            }
            Accessible.name: root.boostSection?.sink ? "Output maximum volume" : "Input maximum volume"
            Accessible.description: root.boostSection ? `Current limit ${Math.round(root.boostCap(root.boostSection.current) * 100)} percent` : ""
            Keys.onEscapePressed: root.boostSection = null
            background: Rectangle {
              x: boostSlider.leftPadding
              y: (boostSlider.height - height) / 2
              width: boostSlider.availableWidth
              height: 6
              radius: height / 2
              color: "#45475a"
              Rectangle {
                x: boostSlider.mirrored ? boostSlider.visualPosition * parent.width : 0
                width: boostSlider.mirrored ? (1 - boostSlider.visualPosition) * parent.width : boostSlider.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: boostSlider.enabled ? "#fab387" : "#6c7086"
              }
            }
            handle: Rectangle {
              x: boostSlider.leftPadding + boostSlider.visualPosition * boostSlider.availableWidth - width / 2
              y: (boostSlider.height - height) / 2
              implicitWidth: 16
              implicitHeight: 16
              radius: width / 2
              color: boostSlider.enabled ? "#fab387" : "#6c7086"
            }
            onMoved: {
              if (root.boostSection && enabled)
                root.setBoostCap(root.boostSection.current, 100 + value * 25)
            }
          }
          RowLayout {
            Layout.fillWidth: true
            Button {
              id: resetButton
              text: "Reset to 100%"
              enabled: boostSlider.enabled && root.boostSection && root.boostCap(root.boostSection.current) > 1
              Keys.onEscapePressed: root.boostSection = null
              background: Rectangle {
                radius: 5
                color: resetButton.hovered && resetButton.enabled ? "#585b70" : "#45475a"
              }
              contentItem: Text {
                text: resetButton.text
                color: resetButton.enabled ? "#cdd6f4" : "#6c7086"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
              }
              onClicked: root.setBoostCap(root.boostSection.current, 100)
            }
          }
        }
      }
    }
  }
}
