pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components as Components
import "AudioBoost.js" as AudioBoost
import "AudioRouting.js" as AudioRouting

PopupWindow {
  id: root

  required property var boostCap
  required property var setBoostCap
  required property bool boostReady
  property var boostSection: null
  property var dropdownSection: null
  property bool devicesTab: false
  property bool applicationsTab: false
  property var cards: []
  property string cardsError: ""
  property bool micPanel: false
  property var streamGroups: [[], []]
  property bool groupingAlive: true
  property string routingError: ""
  property var routingMetadata: ({})
  property bool routingMonitoring: false

  Process {
    id: metadataMonitor
    command: ["stdbuf", "-oL", "pw-metadata", "-m", "-n", "default"]
    running: root.visible && root.applicationsTab
    stdout: SplitParser {
      onRead: data => {
        if (data.startsWith('Found "default" metadata ')) root.routingMonitoring = true
        else root.routingMetadata = AudioRouting.update(root.routingMetadata, data)
      }
    }
    onRunningChanged: if (!running) { root.routingMonitoring = false; root.routingMetadata = ({}) }
    onExited: { root.routingMonitoring = false; root.routingMetadata = ({}) }
  }

  function selectStreamDevice(stream, device, sink) {
    if (routingProcess.running) return
    const streamId = String(stream?.id ?? "")
    const serial = device === null ? "-1" : String(device?.properties?.["object.serial"] ?? "")
    if (!stream?.ready || !stream.audio || !stream.isStream
        || stream.properties?.["media.class"] !== (sink ? "Stream/Output/Audio" : "Stream/Input/Audio")
        || (device !== null && (!device?.ready || !device.audio || device.isStream || device.isSink !== sink))
        || !/^\d+$/.test(streamId) || !/^(?:-1|\d+)$/.test(serial)) {
      routingError = "Cannot select this device: stream or device is unavailable."
      return
    }
    routingError = ""
    routingProcess.command = ["pw-metadata", "-n", "default", "--", streamId, "target.object", serial, "Spa:Id"]
    routingProcess.running = true
  }

  Process {
    id: routingProcess
    stderr: StdioCollector { id: routingStderr }
    onExited: (code, status) => {
      if (code !== 0 || status !== 0)
        root.routingError = "Could not change stream device" + (routingStderr.text.trim() ? `: ${routingStderr.text.trim()}` : ".")
    }
  }

  function scheduleStreamGroups() {
    if (groupingAlive) groupingTimer.restart()
  }

  function rebuildStreamGroups() {
    const groups = [[], []]
    for (const node of Pipewire.nodes.values) {
      if (!node?.ready || !node.audio || !node.isStream) continue
      const props = node.properties || {}
      if ((props["application.name"] === "Quickshell Peak Detect" && props["media.name"] === "Peak detect")
          || props["application.name"] === "Quickshell Stream Meter") continue
      const section = props["media.class"] === "Stream/Output/Audio" ? 0
        : props["media.class"] === "Stream/Input/Audio" ? 1 : -1
      if (section < 0) continue
      const desktop = props["application.desktop-file"]
      const appId = props["application.id"]
      const binary = props["application.process.binary"]
      const key = desktop ? `desktop:${desktop.replace(/\.desktop$/, "")}`
        : appId ? `id:${appId}` : binary ? `binary:${binary}` : null
      let group = key === null ? null : groups[section].find(item => item.key === key)
      if (!group) {
        group = { key: key, nodes: [] }
        groups[section].push(group)
      }
      group.nodes.push(node)
    }
    streamGroups = groups
  }

  Timer {
    id: groupingTimer
    interval: 0
    onTriggered: if (root.groupingAlive) root.rebuildStreamGroups()
  }
  Component.onDestruction: { groupingAlive = false; groupingTimer.stop() }

  Instantiator {
    model: Pipewire.nodes
    delegate: QtObject {
      required property var modelData
      readonly property bool ready: !!modelData?.ready && !!modelData?.audio && !!modelData?.isStream
      readonly property string mediaClass: modelData?.properties?.["media.class"] || ""
      readonly property string desktop: modelData?.properties?.["application.desktop-file"] || ""
      readonly property string appId: modelData?.properties?.["application.id"] || ""
      readonly property string binary: modelData?.properties?.["application.process.binary"] || ""
      onReadyChanged: root.scheduleStreamGroups()
      onMediaClassChanged: root.scheduleStreamGroups()
      onDesktopChanged: root.scheduleStreamGroups()
      onAppIdChanged: root.scheduleStreamGroups()
      onBinaryChanged: root.scheduleStreamGroups()
      Component.onCompleted: root.scheduleStreamGroups()
      Component.onDestruction: root.scheduleStreamGroups()
    }
  }

  function refreshCards() {
    if (!cardsQuery.running) cardsQuery.running = true
  }

  Process {
    id: cardsQuery
    command: ["pw-dump"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.cards = JSON.parse(text).filter(object => object.type === "PipeWire:Interface:Device" && object.info?.props?.["media.class"] === "Audio/Device")
          root.cardsError = ""
        } catch (_) {
          root.cardsError = "Could not read audio devices."
        }
      }
    }
    onExited: code => { if (code !== 0) root.cardsError = "Could not read audio devices." }
  }
  property string micState: "idle"
  property string micError: ""
  property string micFile: ""
  property string micSaveMessage: ""
  property var micWave: []
  property real micPosition: 0
  property double micPlayStarted: 0
  property bool micCommandPending: false

  function micTime(seconds): string {
    const total = Math.floor(seconds)
    return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, "0")}`
  }

  function updateMicPosition() {
    if (micState === "playing") {
      const now = Date.now()
      micPosition = Math.min(micWave.length / 10, micPosition + Math.max(0, now - micPlayStarted) / 1000)
      micPlayStarted = now
      waveform.requestPaint()
    }
  }

  function closeMicTest() {
    micPanel = false
    micStart.stop()
    if (micProcess.running) micProcess.signal(15)
    micState = "idle"
    micWave = []
    micFile = ""
    micSaveMessage = ""
    micPosition = 0
    micCommandPending = false
    waveform.requestPaint()
  }

  Timer {
    interval: 50
    repeat: true
    running: root.micPanel && root.micState === "playing"
    onTriggered: root.updateMicPosition()
  }

  Process {
    id: micProcess
    stdinEnabled: true
    stdout: SplitParser {
      onRead: data => {
        const prefix = "lavfi.astats.Overall.Peak_level="
        if (data.startsWith(prefix)) {
          const db = Number(data.substring(prefix.length))
          const samples = root.micWave.slice()
          samples.push(Number.isFinite(db) ? Math.min(1, Math.pow(10, db / 20)) : 0)
          root.micWave = samples
          waveform.requestPaint()
        } else if (data.startsWith("READY ")) {
          root.micFile = data.substring(6)
          if (root.micState === "playing" || root.micState === "paused") {
            root.micPosition = root.micWave.length / 10
            waveform.requestPaint()
          }
          root.micCommandPending = false
          root.micState = "ready"
        } else if (data === "PLAYING") {
          root.micPlayStarted = Date.now()
          root.micCommandPending = false
          root.micState = "playing"
        } else if (data === "PAUSED") {
          root.updateMicPosition()
          root.micCommandPending = false
          root.micState = "paused"
        } else if (data.startsWith("ERROR ")) {
          root.updateMicPosition()
          root.micCommandPending = false
          root.micError = data.substring(6)
          root.micState = "error"
        }
      }
    }
    stderr: SplitParser { onRead: data => { if (data.trim()) root.micError = data } }
    onExited: (code, status) => {
      if (root.micPanel && root.micState !== "idle" && root.micState !== "starting" && root.micState !== "error") {
        root.micError = root.micError || "Microphone test stopped unexpectedly"
        root.micState = "error"
      }
    }
  }

  Process {
    id: micSave
    stdinEnabled: true
    stdout: SplitParser {
      onRead: data => {
        if (data === "READY") { root.visible = false; micSave.write("open\n") }
        else if (data === "SAVED") saveNotification.command = ["notify-send", "Microphone recording", "Recording saved"]
        else if (data.startsWith("ERROR ")) saveNotification.command = ["notify-send", "Microphone recording", data.substring(6)]
        if (data === "SAVED" || data.startsWith("ERROR ")) saveNotification.running = true
      }
    }
  }
  Process { id: saveNotification }

  Timer {
    id: micStart
    interval: 100
    repeat: true
    onTriggered: {
      if (!root.micPanel || !root.boostSection?.current) { stop(); return }
      if (root.boostSection.captureProcessRunning || micProcess.running) return
      stop()
      micProcess.command = ["bash", decodeURIComponent(Qt.resolvedUrl("mic-test.sh").toString().replace(/^file:\/\//, "")), root.boostSection.current.name]
      micProcess.running = true
      root.micState = "recording"
    }
  }

  function channelName(channel): string {
    const names = {
      "Mono": "MONO", "Front Center": "FC", "Front Left": "FL", "Front Right": "FR",
      "Front Left Center": "FLC", "Front Right Center": "FRC", "Front Left Wide": "FLW", "Front Right Wide": "FRW",
      "Front Center High": "FCH", "Front Left High": "FLH", "Front Right High": "FRH",
      "Low Frequency Effects": "LFE", "Low Frequency Effects 2": "LFE2", "Low Frequency Effects Left": "LLFE", "Low Frequency Effects Right": "RLFE",
      "Side Left": "SL", "Side Right": "SR", "Rear Center": "RC", "Rear Left": "RL", "Rear Right": "RR",
      "Rear Left Center": "RLC", "Rear Right Center": "RRC", "Top Center": "TC", "Top Front Center": "TFC",
      "Top Front Left": "TFL", "Top Front Right": "TFR", "Top Front Left Center": "TFLC", "Top Front Right Center": "TFRC",
      "Top Side Left": "TSL", "Top Side Right": "TSR", "Top Rear Center": "TRC", "Top Rear Left": "TRL", "Top Rear Right": "TRR",
      "Bottom Center": "BC", "Bottom Left Center": "BLC", "Bottom Right Center": "BRC"
    }
    return names[PwAudioChannel.toString(channel)] || ""
  }

  function isBluetooth(node): bool {
    return node?.properties?.["device.api"] === "bluez5" || (node?.name || "").startsWith("bluez_")
  }

  function deviceGlyph(node): string {
    if (!node) return ""
    const props = node.properties || {}
    const form = (props["device.form-factor"] || "").toLowerCase()
    const icon = (props["device.icon-name"] || "").toLowerCase()
    if (form === "headphone" || form === "headphones" || form === "headset" || icon.includes("headphone") || icon.includes("headset"))
      return Components.NerdGlyphs.headphones
    if (isBluetooth(node))
      return Components.NerdGlyphs.bluetooth
    return node.isSink ? Components.NerdGlyphs.audioDevice : Components.NerdGlyphs.microphone
  }

  onVisibleChanged: {
    if (!visible) { dropdownSection = null; closeMicTest(); boostSection = null }
    else if (devicesTab) refreshCards()
  }

  color: "transparent"
  grabFocus: true
  implicitWidth: 380
  implicitHeight: Math.ceil(Math.max(panel.height, (dropdownSection?.menuItem.y ?? 0) + (dropdownSection?.menuItem.height ?? 0)))
  mask: Region {
    item: panel
    Region {
      x: root.dropdownSection?.menuItem.x ?? 0
      y: root.dropdownSection?.menuItem.y ?? 0
      width: root.dropdownSection?.menuItem.width ?? 0
      height: root.dropdownSection?.menuItem.height ?? 0
    }
  }

  Item {
    id: dropdownLayer
    anchors.fill: parent
    z: 2

    MouseArea {
      anchors.fill: parent
      enabled: root.dropdownSection !== null
      onClicked: root.dropdownSection = null
    }
  }

  PwObjectTracker {
    objects: Pipewire.nodes.values
  }
  PwObjectTracker {
    objects: Pipewire.linkGroups.values
  }

  Rectangle {
    id: panel
    width: parent.width
    readonly property int padding: 14
    readonly property real naturalHeight: 2 * padding + heading.implicitHeight + 2 * controls.spacing + 40 + (root.devicesTab ? cardList.implicitHeight : root.applicationsTab ? applicationSections.implicitHeight : sections.implicitHeight)
    height: Math.ceil(Math.max(Math.min(naturalHeight, 450), boostOverlay.visible ? settingsCard.height + 2 * padding : 0))
    radius: 8
    color: "#1e1e2e"
    border.color: "#585b70"

    ColumnLayout {
      id: controls
      anchors.fill: parent
      anchors.margins: panel.padding
      spacing: 10
      enabled: !boostOverlay.visible
      focus: true
      Keys.onEscapePressed: {
        if (root.dropdownSection) root.dropdownSection = null
        else root.visible = false
      }

      Text {
        id: heading
        text: "AUDIO DEVICES"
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
            model: ["Controls", "Applications", "Devices"]
            delegate: Rectangle {
              id: audioTab
              required property int index
              required property string modelData
              readonly property bool selected: index === (root.devicesTab ? 2 : root.applicationsTab ? 1 : 0)
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: 4
              color: selected ? "#45475a" : audioTabMouse.containsMouse ? "#313244" : "transparent"
              Text {
                anchors.centerIn: parent
                text: audioTab.modelData
                color: audioTab.selected ? "#cdd6f4" : "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
                font.bold: true
              }
              MouseArea {
                id: audioTabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.dropdownSection = null
                  root.devicesTab = audioTab.index === 2
                  root.applicationsTab = audioTab.index === 1
                  if (root.devicesTab) root.refreshCards()
                }
              }
            }
          }
        }
      }

      ScrollView {
        id: cardsScroll
        visible: root.devicesTab
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        contentHeight: cardList.implicitHeight
        clip: true
        ColumnLayout {
          id: cardList
          width: cardsScroll.availableWidth
          spacing: 12
          Text {
            visible: root.cardsError !== "" || (!cardsQuery.running && root.cards.length === 0)
            text: root.cardsError || "No audio devices found"
            color: "#a6adc8"
            font.pixelSize: 11
          }
          Repeater {
            model: root.cards
            delegate: ColumnLayout {
              required property var modelData
              Layout.fillWidth: true
              Text {
                Layout.fillWidth: true
                text: parent.modelData.info.props["device.description"] || parent.modelData.info.props["device.name"] || "Audio device"
                color: "#fab387"
                font.family: "Monaspace Krypton"
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
              }
              BluetoothProfiles {
                id: cardPicker
                Layout.fillWidth: true
                deviceId: parent.modelData.id
                overlayLayer: dropdownLayer
                expanded: root.dropdownSection === cardPicker
                onToggleRequested: root.dropdownSection = expanded ? null : cardPicker
                onCloseRequested: root.dropdownSection = null
                onProfileChanged: root.refreshCards()
              }
            }
          }
        }
      }

      ScrollView {
        id: applicationsScroll
        visible: root.applicationsTab
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        contentHeight: applicationSections.implicitHeight
        clip: true

        ColumnLayout {
          id: applicationSections
          width: applicationsScroll.availableWidth
          spacing: 12
          Text {
            Layout.fillWidth: true
            visible: root.routingError !== ""
            text: root.routingError
            color: "#f38ba8"
            font.pixelSize: 10
            wrapMode: Text.Wrap
          }
          Repeater {
            model: ["PLAYBACK", "RECORDING"]
            delegate: ColumnLayout {
              id: appSection
              required property int index
              required property string modelData
              readonly property var groups: root.streamGroups[index]
              Layout.fillWidth: true
              spacing: 6
              Text {
                text: appSection.modelData
                color: "#fab387"
                font.family: "Monaspace Krypton"
                font.pixelSize: 12
                font.bold: true
              }
              Text {
                visible: appSection.groups.length === 0
                text: appSection.index === 0 ? "No playback streams" : "No recording streams"
                color: "#a6adc8"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
              }
              Repeater {
                model: appSection.groups
                delegate: ColumnLayout {
                  id: appGroup
                  required property var modelData
                  readonly property var firstNode: modelData.nodes[0]
                  readonly property string name: firstNode?.properties?.["application.name"] || firstNode?.description || firstNode?.name || "Unknown application"
                  readonly property string iconSource: {
                    const props = firstNode?.properties || {}
                    const explicitIcon = props["application.icon-name"]
                    if (explicitIcon) {
                      const path = Quickshell.iconPath(explicitIcon, true)
                      if (path) return path
                    }
                    const desktopId = props["application.desktop-file"]
                    const entry = (desktopId && DesktopEntries.byId(desktopId.replace(/\.desktop$/, "")))
                      || (props["application.id"] && DesktopEntries.heuristicLookup(props["application.id"]))
                      || (props["application.process.binary"] && DesktopEntries.heuristicLookup(props["application.process.binary"]))
                      || (props["application.name"] && DesktopEntries.heuristicLookup(props["application.name"]))
                    return entry?.icon ? Quickshell.iconPath(entry.icon, true) : ""
                  }
                  Layout.fillWidth: true
                  Layout.bottomMargin: 8
                  spacing: 2
                  RowLayout {
                    Layout.fillWidth: true
                    IconImage {
                      id: streamIcon
                      visible: appGroup.iconSource !== "" && streamIcon.status === Image.Ready
                      source: appGroup.iconSource
                      implicitSize: 16
                    }
                    Text {
                      Layout.fillWidth: true
                      text: appGroup.name
                      color: "#cdd6f4"
                      font.family: "Monaspace Krypton"
                      font.pixelSize: 11
                      elide: Text.ElideRight
                    }
                  }
                  Repeater {
                    model: appGroup.modelData.nodes
                    delegate: ColumnLayout {
                      id: stream
                      required property var modelData
                      readonly property var node: modelData
                      readonly property bool available: !!node?.ready && !!node?.audio && node.isStream
                        && node.properties?.["media.class"] === (appSection.index === 0 ? "Stream/Output/Audio" : "Stream/Input/Audio")
                      readonly property string name: appGroup.name
                      readonly property string mediaName: node?.properties?.["media.name"] || ""
                      readonly property var preference: AudioRouting.preference(root.routingMetadata, node, root.routingMonitoring)
                      readonly property bool expanded: root.dropdownSection === stream
                      readonly property alias menuItem: streamDeviceMenu
                      readonly property var devices: {
                        const result = []
                        for (const group of Pipewire.linkGroups.values) {
                          if (group.state === PwLinkState.Error || group.state === PwLinkState.Unlinked) continue
                          const other = appSection.index === 0
                            ? (group.source === node ? group.target : null)
                            : (group.target === node ? group.source : null)
                          if (other?.ready && other.audio && !other.isStream
                              && other.isSink === (appSection.index === 0) && !result.includes(other)) result.push(other)
                        }
                        return result
                      }
                      property real peak: 0
                      Process {
                        id: streamMeter
                        command: ["python3", decodeURIComponent(Qt.resolvedUrl("stream-meter.py").toString().replace(/^file:\/\//, "")), String(stream.node?.properties?.["object.serial"] || "")]
                        running: root.visible && root.applicationsTab && appSection.index === 0 && stream.available
                        stdout: SplitParser {
                          onRead: data => { const value = Number(data); if (Number.isFinite(value)) stream.peak = value }
                        }
                        onRunningChanged: if (!running) stream.peak = 0
                        onExited: stream.peak = 0
                      }
                      Component.onDestruction: if (root.dropdownSection === stream) root.dropdownSection = null
                      visible: available
                      Layout.fillWidth: true
                      Layout.bottomMargin: available ? 8 : 0
                      spacing: 2
                      Text {
                        Layout.fillWidth: true
                        visible: stream.mediaName !== "" && stream.mediaName !== stream.name
                        text: stream.mediaName
                        color: "#a6adc8"
                        font.family: "Monaspace Krypton"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        ToolTip.visible: truncated && mediaHover.hovered
                        ToolTip.text: text
                        HoverHandler { id: mediaHover }
                      }
                      Rectangle {
                        id: streamSelector
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: 5
                        color: streamSelectorMouse.containsMouse ? "#45475a" : "#313244"
                        Text {
                          anchors.left: parent.left
                          anchors.right: streamArrow.left
                          anchors.leftMargin: 9
                          anchors.rightMargin: 6
                          anchors.verticalCenter: parent.verticalCenter
                          text: (stream.preference.kind === "follow" ? "Follow default" : stream.preference.kind === "pinned" ? "Pinned" : "Preference unknown")
                            + " · " + (stream.devices.length === 0 ? "No direct device" : stream.devices.length > 1 ? "Multiple devices" : (stream.devices[0].description || stream.devices[0].name || "Unknown device"))
                          color: "#cdd6f4"
                          font.family: "Monaspace Krypton"
                          font.pixelSize: 10
                          elide: Text.ElideRight
                        }
                        Text {
                          id: streamArrow
                          anchors.right: parent.right
                          anchors.rightMargin: 9
                          anchors.verticalCenter: parent.verticalCenter
                          text: stream.expanded ? "▲" : "▼"
                          color: "#fab387"
                          font.pixelSize: 10
                        }
                        MouseArea {
                          id: streamSelectorMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          enabled: stream.available && !routingProcess.running
                          cursorShape: Qt.PointingHandCursor
                          onClicked: root.dropdownSection = stream.expanded ? null : stream
                        }
                        DropdownMenu {
                          id: streamDeviceMenu
                          selector: streamSelector
                          overlayLayer: dropdownLayer
                          visible: stream.expanded
                          onCloseRequested: root.dropdownSection = null
                          content: [
                            DropdownOption {
                              Layout.fillWidth: true
                              Layout.preferredHeight: 32
                              active: stream.preference.kind === "follow"
                              text: "Follow default"
                              onClicked: {
                                root.selectStreamDevice(stream.node, null, appSection.index === 0)
                                root.dropdownSection = null
                              }
                            },
                            Repeater {
                            model: Pipewire.nodes
                            delegate: DropdownOption {
                              required property var modelData
                              readonly property var node: modelData
                              readonly property bool available: !!node?.ready && !!node?.audio && !node.isStream && node.isSink === (appSection.index === 0)
                              visible: available
                              Layout.fillWidth: true
                              Layout.preferredHeight: visible ? 32 : 0
                              active: AudioRouting.matches(stream.preference, node)
                              glyph: root.deviceGlyph(node)
                              text: node?.description || node?.name || "Unknown device"
                              onClicked: {
                                root.selectStreamDevice(stream.node, node, appSection.index === 0)
                                root.dropdownSection = null
                              }
                            }
                            }
                          ]
                        }
                      }
                  RowLayout {
                    Layout.fillWidth: true
                    Button {
                      id: streamMute
                      Layout.preferredWidth: 32
                      Layout.preferredHeight: 32
                      padding: 0
                      hoverEnabled: true
                      enabled: stream.available
                      Accessible.name: (stream.node?.audio?.muted ? "Unmute " : "Mute ") + stream.name
                      ToolTip.visible: hovered
                      ToolTip.text: Accessible.name
                      background: Rectangle { radius: 5; color: streamMute.hovered ? "#45475a" : "#313244" }
                      contentItem: Text {
                        text: appSection.index === 0
                          ? (stream.node?.audio?.muted ? Components.NerdGlyphs.speakerMuted : Components.NerdGlyphs.speakerHigh)
                          : (stream.node?.audio?.muted ? Components.NerdGlyphs.microphoneMuted : Components.NerdGlyphs.microphone)
                        color: "#fab387"
                        font.family: "Symbols Nerd Font Mono"
                        font.pixelSize: 15
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                      }
                      onClicked: if (stream.node?.ready && stream.node?.audio) stream.node.audio.muted = !stream.node.audio.muted
                    }
                    ColumnLayout {
                      Layout.fillWidth: true
                      spacing: 0
                    Slider {
                      id: streamSlider
                      Layout.fillWidth: true
                      implicitHeight: 32
                      leftPadding: 8
                      rightPadding: 8
                      from: 0
                      to: Math.max(1, stream.node?.audio?.volume ?? 0)
                      value: stream.node?.audio?.volume ?? 0
                      enabled: stream.available
                      Accessible.name: stream.name + " volume"
                      background: Rectangle {
                        x: streamSlider.leftPadding
                        y: (streamSlider.height - height) / 2
                        width: streamSlider.availableWidth
                        height: 6
                        radius: height / 2
                        color: "#45475a"
                        Rectangle {
                          x: streamSlider.mirrored ? streamSlider.visualPosition * parent.width : 0
                          width: (streamSlider.mirrored ? 1 - streamSlider.visualPosition : streamSlider.visualPosition) * parent.width
                          height: parent.height
                          radius: parent.radius
                          color: stream.node?.audio?.muted ? "#6c7086" : "#fab387"
                        }
                      }
                      handle: Rectangle {
                        x: streamSlider.leftPadding + streamSlider.visualPosition * streamSlider.availableWidth - width / 2
                        y: (streamSlider.height - height) / 2
                        implicitWidth: 16
                        implicitHeight: 16
                        radius: width / 2
                        color: stream.node?.audio?.muted ? "#6c7086" : "#fab387"
                      }
                      onMoved: {
                        if (!stream.node?.ready || !stream.node?.audio) return
                        stream.node.audio.volume = value
                        stream.node.audio.muted = false
                      }
                    }
                    Rectangle {
                      visible: appSection.index === 0
                      Layout.fillWidth: true
                      Layout.leftMargin: streamSlider.leftPadding
                      Layout.rightMargin: streamSlider.rightPadding
                      implicitHeight: 3
                      radius: height / 2
                      color: "#45475a"
                      Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, stream.peak))
                        height: parent.height
                        radius: parent.radius
                        color: "#a6e3a1"
                      }
                    }
                    }
                    Text {
                      Layout.preferredWidth: 36
                      horizontalAlignment: Text.AlignRight
                      text: `${Math.round((stream.node?.audio?.volume ?? 0) * 100)}%`
                      color: "#cdd6f4"
                      font.family: "Monaspace Krypton"
                      font.pixelSize: 11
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

      ScrollView {
        id: sectionsScroll
        visible: !root.devicesTab && !root.applicationsTab
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        contentHeight: sections.implicitHeight
        clip: true

        ColumnLayout {
          id: sections
          width: parent.width
          spacing: 12

          Repeater {
            model: ["OUTPUT", "INPUT"]
            delegate: ColumnLayout {
              id: section
              required property int index
              required property string modelData
              readonly property bool sink: index === 0
              readonly property bool expanded: root.dropdownSection === section
              readonly property alias selectorItem: selector
              readonly property alias menuItem: deviceMenu
              readonly property var current: sink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
              property bool previewEnabled: false
              property string captureTarget: ""
              property bool captureFailed: false
              property bool testFailed: false
              readonly property var channelMap: Array.from(current?.audio?.channels || [], channel => root.channelName(channel))
              readonly property bool hasChannelControls: !!current?.ready && channelMap.length > 1
              property bool showChannels: false
              onHasChannelControlsChanged: if (!hasChannelControls) showChannels = false
              readonly property bool testRunning: testProcess.running
              readonly property bool captureProcessRunning: captureProcess.running
              function testChannel(index) {
                const map = channelMap
                const expressions = map.map((_, i) => i === index ? "0.1*sin(2*PI*440*t)" : "0").join("|")
                testFailed = false
                testProcess.command = ["bash", "-o", "pipefail", "-c", 'ffmpeg -v error -f lavfi -i "$1" -af "afade=t=in:st=0:d=0.02,afade=t=out:st=0.38:d=0.02" -f s16le -acodec pcm_s16le - | pw-play --target "$2" --properties "{ node.dont-fallback = true node.dont-move = true }" --raw --rate 48000 --channels "$3" --channel-map "$4" --format s16 --volume 0.7 -', "speaker-test", `aevalsrc=${expressions}:s=48000:d=0.4`, current.name, String(map.length), map.join(",")]
                testProcess.running = true
              }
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
                showChannels = false
                if (current && current.name !== captureTarget) previewEnabled = false
                if (root.boostSection === section) { root.closeMicTest(); root.boostSection = null }
                testProcess.running = false
                testFailed = false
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
                  && (section.sink || (section.automaticInput && !root.micPanel))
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

              Process {
                id: testProcess
                stderr: SplitParser {
                  onRead: data => console.warn(`Speaker test: ${data}`)
                }
                onExited: (exitCode, exitStatus) => {
                  if (exitCode !== 0) {
                    console.warn(`Speaker test exited with code ${exitCode}`)
                    section.testFailed = true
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
                id: selector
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
                  onClicked: {
                    root.dropdownSection = section.expanded ? null : section
                  }
                }
                DropdownMenu {
                  id: deviceMenu
                  selector: selector
                  overlayLayer: dropdownLayer
                  visible: section.expanded
                  onCloseRequested: root.dropdownSection = null
                  content: Repeater {
                    model: Pipewire.nodes
                    delegate: DropdownOption {
                      id: device
                      required property var modelData
                      readonly property var node: modelData
                      readonly property bool available: !!node?.ready && !!node?.audio && !node.isStream && node.isSink === section.sink
                      visible: available
                      Layout.fillWidth: true
                      Layout.preferredHeight: visible ? 32 : 0
                      active: node === section.current
                      glyph: root.deviceGlyph(node)
                      text: node?.description || node?.name || "Unknown device"
                      onClicked: {
                        if (section.sink)
                          Pipewire.preferredDefaultAudioSink = node
                        else
                          Pipewire.preferredDefaultAudioSource = node
                        root.dropdownSection = null
                      }
                    }
                  }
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
                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 0

                  Repeater {
                    model: section.showChannels ? section.channelMap.length : 1
                    delegate: RowLayout {
                      id: volumeRow
                      required property int index
                      readonly property var audio: section.current?.audio
                      readonly property int channelIndex: section.showChannels ? index : -1
                      readonly property real level: (channelIndex < 0 ? audio?.volume : audio?.volumes[channelIndex]) ?? 0
                      readonly property string channelLabel: section.channelMap[index] || `${index + 1}`
                      Layout.fillWidth: true
                      spacing: 2

                      Text {
                        visible: volumeRow.channelIndex >= 0
                        Layout.preferredWidth: 30
                        text: volumeRow.channelLabel
                        horizontalAlignment: Text.AlignRight
                        color: "#a6adc8"
                        font.family: "Monaspace Krypton"
                        font.pixelSize: 11
                      }
                      Slider {
                        id: volumeSlider
                        Layout.fillWidth: true
                        implicitHeight: 32
                        leftPadding: 8
                        rightPadding: 8
                        from: 0
                        to: Math.max(root.boostCap(section.current), volumeRow.level)
                        value: volumeRow.level
                        Accessible.name: (section.sink ? "Output" : "Input") + (volumeRow.channelIndex < 0
                          ? " volume" : ` channel ${volumeRow.channelLabel} volume`)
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
                            color: !volumeSlider.enabled || volumeRow.audio?.muted ? "#6c7086" : "#fab387"
                          }
                          Rectangle {
                            readonly property real threshold: parent.width / volumeSlider.to
                            readonly property real boostedWidth: parent.width * Math.max(0, volumeSlider.value - 1) / volumeSlider.to
                            x: volumeSlider.mirrored ? parent.width - threshold - width : threshold
                            width: boostedWidth
                            height: parent.height
                            color: !volumeSlider.enabled || volumeRow.audio?.muted ? "#585b70" : "#f38ba8"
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
                          color: !volumeSlider.enabled || volumeRow.audio?.muted ? "#6c7086" : "#fab387"
                        }
                        onMoved: {
                          const audio = volumeRow.audio
                          if (!audio) return
                          const level = AudioBoost.limit(volumeRow.level, value, root.boostCap(section.current))
                          const channel = volumeRow.channelIndex
                          if (channel < 0) {
                            audio.volume = level
                          } else {
                            const volumes = Array.from(audio.volumes)
                            if (channel >= volumes.length) return
                            volumes[channel] = level
                            audio.volumes = volumes
                          }
                          audio.muted = false
                        }
                      }
                      Text {
                        Layout.preferredWidth: 32
                        horizontalAlignment: Text.AlignRight
                        text: volumeRow.audio ? `${Math.round(volumeRow.level * 100)}%` : "--%"
                        color: "#cdd6f4"
                        font.family: "Monaspace Krypton"
                        font.pixelSize: 11
                      }
                    }
                  }
                  Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: (section.showChannels ? 32 : 0) + 8
                    Layout.rightMargin: 42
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
                    Text {
                      x: parent.width + 10
                      anchors.verticalCenter: parent.verticalCenter
                      width: 58
                      horizontalAlignment: Text.AlignRight
                      text: section.captureFailed ? "Error" : !section.meterEnabled ? "-- dB" : section.meterDisplayedPeak <= 0 ? "−∞ dB" : `${Math.round(20 * Math.log10(section.meterDisplayedPeak))} dB`
                      color: "#a6adc8"
                      font.family: "Monaspace Krypton"
                      font.pixelSize: 10
                    }
                  }
                }
                Button {
                  id: channelsButton
                  visible: section.hasChannelControls
                  Layout.alignment: Qt.AlignTop
                  Layout.preferredWidth: 32
                  Layout.preferredHeight: 32
                  padding: 0
                  hoverEnabled: true
                  Accessible.name: section.showChannels ? "Show overall volume" : "Show channels"
                  ToolTip.visible: hovered
                  ToolTip.text: Accessible.name
                  background: Rectangle {
                    radius: 5
                    color: channelsButton.hovered || section.showChannels ? "#45475a" : "transparent"
                  }
                  contentItem: Text {
                    text: "CH"
                    color: section.showChannels ? "#fab387" : "#a6adc8"
                    font.family: "Monaspace Krypton"
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                  }
                  onClicked: section.showChannels = !section.showChannels
                }
                Button {
                  id: boostButton
                  Layout.alignment: Qt.AlignTop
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
              RowLayout {
                visible: !section.sink && !!section.current && !section.automaticInput
                Layout.fillWidth: true
                spacing: 4
                CheckBox {
                  id: previewCheck
                  checked: section.previewEnabled
                  onToggled: {
                    section.captureFailed = false
                    section.captureTarget = checked ? (section.current?.name || "") : ""
                    section.previewEnabled = checked
                  }
                  text: "Enable mic meter"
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
                Label {
                  id: previewInfo
                  visible: root.isBluetooth(section.current)
                  text: "ⓘ"
                  color: "#a6adc8"
                  font.pixelSize: 13
                  Accessible.name: "Microphone meter information"
                  ToolTip {
                    visible: infoHover.hovered
                    width: 220
                    background: Rectangle {
                      color: "#313244"
                      radius: 5
                      border.color: "#585b70"
                    }
                    contentItem: Text {
                      text: "Mic preview may switch Bluetooth to a headset profile, reducing playback quality until disabled."
                      wrapMode: Text.Wrap
                      color: "#cdd6f4"
                      font.pixelSize: 11
                    }
                  }
                  HoverHandler { id: infoHover }
                }
                Item { Layout.fillWidth: true }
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
        id: settingsCard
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
            MicTestButton {
              visible: root.micPanel
              Layout.preferredWidth: 28
              text: "Back to settings"
              glyph: Components.NerdGlyphs.back
              ToolTip.visible: hovered
              ToolTip.text: text
              onClicked: root.closeMicTest()
            }
            Text {
              Layout.fillWidth: true
              text: root.micPanel ? "TEST MICROPHONE" : root.boostSection?.sink ? "OUTPUT DEVICE SETTINGS" : "INPUT DEVICE SETTINGS"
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
              Keys.onEscapePressed: {
                if (root.dropdownSection) root.dropdownSection = null
                else { root.closeMicTest(); root.boostSection = null }
              }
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
              onClicked: { root.dropdownSection = null; root.closeMicTest(); root.boostSection = null }
            }
          }
          Button {
            id: micButton
            visible: !!root.boostSection && !root.boostSection.sink && !root.micPanel
            Layout.fillWidth: true
            implicitHeight: 34
            text: "Test microphone"
            background: Rectangle {
              radius: 5
              color: micButton.hovered ? "#45475a" : "#393b50"
              border.color: "#585b70"
            }
            contentItem: RowLayout {
              spacing: 8
              Components.NerdIcon { glyph: Components.NerdGlyphs.microphone; color: "#a6e3a1" }
              Text {
                Layout.fillWidth: true
                text: micButton.text
                color: "#cdd6f4"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
              }
              Text { text: "›"; color: "#a6adc8"; font.pixelSize: 18 }
            }
            onClicked: { root.boostSection.previewEnabled = false; root.micPanel = true }
          }
          ColumnLayout {
            visible: root.micPanel
            Layout.fillWidth: true
            Text {
              visible: root.isBluetooth(root.boostSection?.current)
              text: "Recording may switch Bluetooth headset profiles."
              color: "#f9e2af"
              wrapMode: Text.Wrap
              Layout.fillWidth: true
              font.pixelSize: 11
            }
            Canvas {
              id: waveform
              Layout.fillWidth: true
              Layout.preferredHeight: 70
              onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = "#292b3d"
                ctx.fillRect(0, 0, width, height)
                ctx.strokeStyle = "#45475a"
                ctx.lineWidth = 0.5
                ctx.beginPath()
                for (let x = 0; x < width; x += width / 6) {
                  ctx.moveTo(x, 0)
                  ctx.lineTo(x, height)
                }
                for (let y = height / 4; y < height; y += height / 4) {
                  ctx.moveTo(0, y)
                  ctx.lineTo(width, y)
                }
                ctx.stroke()
                ctx.lineWidth = 1
                ctx.strokeStyle = "#a6e3a1"
                ctx.beginPath()
                const samples = root.micWave
                const position = root.micState === "ready" ? root.micPosition : Math.max(0, root.micPosition - 0.15)
                const start = ["playing", "paused", "ready"].includes(root.micState)
                  ? Math.min(Math.max(0, samples.length - 300), Math.max(0, position * 10 - 150))
                  : Math.max(0, samples.length - 300)
                for (let i = Math.floor(start); i < Math.min(samples.length, start + 300); ++i) {
                  const x = (i - start) * width / 300
                  const h = Math.max(1, samples[i] * height / 2)
                  ctx.moveTo(x, height / 2 - h)
                  ctx.lineTo(x, height / 2 + h)
                }
                ctx.stroke()
                if (["playing", "paused", "ready"].includes(root.micState)) {
                  // Approximate output latency; actual buffering varies by device.
                  const x = (Math.min(samples.length, position * 10) - start) * width / 300
                  ctx.strokeStyle = "#f9e2af"
                  ctx.beginPath()
                  ctx.moveTo(x, 0)
                  ctx.lineTo(x, height)
                  ctx.stroke()
                }
              }
            }
            RowLayout {
              MicTestButton {
                text: root.micState === "recording" ? "Stop" : "Record"
                glyph: root.micState === "recording" ? Components.NerdGlyphs.stop : Components.NerdGlyphs.record
                foreground: root.micState === "recording" ? "#cdd6f4" : "#f38ba8"
                ToolTip.visible: hovered
                ToolTip.text: text
                enabled: root.micState !== "starting" && root.micState !== "stopping" && root.micState !== "playing" && !!root.boostSection?.current?.name
                onClicked: {
                  if (root.micState === "recording") {
                    root.micState = "stopping"
                    micProcess.write("stop\n")
                  } else {
                    if (micProcess.running) micProcess.signal(15)
                    root.boostSection.previewEnabled = false
                    root.micWave = []
                    root.micFile = ""
                    root.micSaveMessage = ""
                    root.micPosition = 0
                    waveform.requestPaint()
                    root.micError = ""
                    root.micState = "starting"
                    micStart.start()
                  }
                }
              }
              MicTestButton {
                text: root.micState === "playing" ? "Pause" : root.micState === "paused" ? "Resume" : "Play"
                glyph: root.micState === "playing" ? Components.NerdGlyphs.pause : Components.NerdGlyphs.play
                ToolTip.visible: hovered
                ToolTip.text: text
                enabled: !root.micCommandPending && ["ready", "playing", "paused"].includes(root.micState)
                onClicked: {
                  root.micCommandPending = true
                  if (root.micState === "ready") {
                    root.micPosition = 0
                    waveform.requestPaint()
                    micProcess.write("play\n")
                  } else {
                    micProcess.write(root.micState === "playing" ? "pause\n" : "resume\n")
                  }
                }
              }
              MicTestButton {
                text: "Save recording"
                glyph: "\uf019"
                ToolTip.visible: hovered
                ToolTip.text: text
                enabled: !micSave.running && !!root.micFile && ["ready", "playing", "paused"].includes(root.micState)
                onClicked: {
                  root.micSaveMessage = ""
                  micSave.command = ["python3", decodeURIComponent(Qt.resolvedUrl("mic-save.py").toString().replace(/^file:\/\//, "")), root.micFile]
                  micSave.running = true
                }
              }
              Item { Layout.fillWidth: true }
              Rectangle {
                width: 6
                height: 6
                radius: 3
                color: root.micState === "recording" ? "#f38ba8" : root.micState === "playing" ? "#a6e3a1" : "#6c7086"
              }
              Text {
                text: root.micState.charAt(0).toUpperCase() + root.micState.slice(1)
                color: "#a6adc8"
                font.pixelSize: 11
              }
              Text {
                text: root.micTime(root.micState === "playing" || root.micState === "paused" ? root.micPosition : root.micWave.length / 10)
                color: "#cdd6f4"
                font.family: "Monaspace Krypton"
                font.pixelSize: 11
              }
            }
            Text {
              visible: !!root.micSaveMessage
              text: root.micSaveMessage
              color: "#a6adc8"
              font.pixelSize: 11
              wrapMode: Text.Wrap
              Layout.fillWidth: true
            }
            Text {
              visible: root.micError !== ""
              text: root.micError
              color: "#f38ba8"
              wrapMode: Text.Wrap
              Layout.fillWidth: true
              font.pixelSize: 10
            }
          }
          Text {
            visible: !!root.boostSection?.sink && root.boostSection.channelMap.length > 0 && root.boostSection.channelMap.every(name => name !== "")
            Layout.topMargin: 8
            text: "Test speakers"
            color: "#cdd6f4"
            font.family: "Monospace Krypton"
            font.pixelSize: 13
            font.bold: true
          }
          Flow {
            Layout.fillWidth: true
            visible: !!root.boostSection?.sink && root.boostSection.channelMap.length > 0 && root.boostSection.channelMap.every(name => name !== "" && name !== "UNK" && name !== "NA")
            spacing: 5
            Repeater {
              model: root.boostSection?.channelMap || []
              delegate: Button {
                id: channelButton
                required property int index
                required property string modelData
                text: modelData
                enabled: !!root.boostSection && !root.boostSection.testRunning && !!root.boostSection.current?.ready
                implicitWidth: Math.max(42, channelLabel.implicitWidth + 18)
                implicitHeight: 25
                Accessible.name: `Test ${modelData} speaker`
                background: Rectangle { radius: 4; color: channelButton.hovered ? "#6c7086" : "#45475a" }
                contentItem: Text {
                  id: channelLabel
                  text: channelButton.text
                  color: "#cdd6f4"
                  font.family: "Monaspace Krypton"
                  font.pixelSize: 10
                  horizontalAlignment: Text.AlignHCenter
                  verticalAlignment: Text.AlignVCenter
                }
                onClicked: root.boostSection.testChannel(index)
              }
            }
            Text {
              visible: !!root.boostSection?.testFailed
              text: "Speaker test failed"
              color: "#f38ba8"
              font.pixelSize: 10
            }
          }

          Loader {
            id: bluetoothProfiles
            readonly property int cardId: Number(root.boostSection?.current?.properties?.["device.id"] ?? 0)
            active: !root.micPanel && cardId > 0
            visible: active
            Layout.fillWidth: true
            Layout.topMargin: 8
            sourceComponent: BluetoothProfiles {
              id: profilePicker
              deviceId: bluetoothProfiles.cardId
              overlayLayer: dropdownLayer
              expanded: root.dropdownSection === profilePicker
              onToggleRequested: root.dropdownSection = expanded ? null : profilePicker
              onCloseRequested: root.dropdownSection = null
              onProfileChanged: if (root.devicesTab) root.refreshCards()
            }
          }

          Text {
            visible: !root.micPanel
            Layout.topMargin: 6
            text: "Max volume override"
            color: "#cdd6f4"
            font.family: "Monaspace Krypton"
            font.pixelSize: 13
            font.bold: true
          }
          Text {
            Layout.fillWidth: true
            visible: !root.micPanel
            text: root.boostSection ? `${Math.round(root.boostCap(root.boostSection.current) * 100)}%` : "--%"
            color: "#cdd6f4"
            font.family: "Monospace Krypton"
            font.pixelSize: 18
            horizontalAlignment: Text.AlignHCenter
          }
          Slider {
            id: boostSlider
            visible: !root.micPanel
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
            visible: !root.micPanel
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
