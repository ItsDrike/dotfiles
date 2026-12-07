pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "../components" as Components

PopupWindow {
  id: root
  required property var battery
  property var powerData: ({ profiles: [], activeProfile: "", thresholdSupported: false, thresholdEnabled: null, state: 0, seconds: 0 })
  property var idleState: null
  property bool idleRefreshQueued: false
  property bool staleIdleSample: false
  readonly property real charge: Math.max(0, Math.min(1, root.battery?.percentage ?? 0))
  readonly property color chargeColor: charge <= 0.2 ? "#f38ba8" : charge <= 0.5 ? "#f9e2af" : "#a6e3a1"
  property string error: ""
  property var profiles: []
  readonly property string nativeProfile: PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver" : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
  readonly property int batteryState: root.battery?.state ?? UPowerDeviceState.Unknown
  readonly property real batterySeconds: batteryState === UPowerDeviceState.Charging ? (root.battery?.timeToFull ?? 0) : (root.battery?.timeToEmpty ?? 0)
  readonly property var watts: root.battery?.ready && Number.isFinite(root.battery.changeRate) && root.battery.changeRate >= 0 ? root.battery.changeRate : null
  readonly property var health: root.battery?.ready && root.battery.healthSupported && Number.isFinite(root.battery.healthPercentage) && root.battery.healthPercentage > 0 && root.battery.healthPercentage <= 100 ? root.battery.healthPercentage : null
  property string pendingProfile: ""
  property string pendingKind: ""
  property var pendingValue: null
  property bool refreshQueued: false
  property bool staleSample: false
  property bool configuring: false
  property var annotation: null
  property string annotationIdentity: ""
  property string annotationError: ""
  property var draftStart: null
  property var draftEnd: null
  readonly property bool annotationChanged: draftStart !== (annotation?.start ?? null) || draftEnd !== (annotation?.end ?? null)
  readonly property var matchedBattery: {
    const native = root.battery?.nativePath ?? ""
    const name = native.split("/").pop()
    const matches = (root.powerData.hardwareThresholds ?? []).filter(b => b.id === name && b.upowerPath === root.powerData.batteryPath)
    return name && matches.length === 1 ? matches[0] : null
  }
  readonly property var endLimit: root.annotation?.end ?? root.matchedBattery?.end?.value
  readonly property bool startChanged: hardwareStart.enabled && hardwareStart.value !== root.matchedBattery?.start?.value
  readonly property bool endChanged: hardwareEnd.enabled && hardwareEnd.value !== root.matchedBattery?.end?.value
  function loadAnnotation(): void {
    const identity = root.matchedBattery?.identity ?? ""
    if (identity === annotationIdentity) return
    annotationIdentity = identity
    annotation = null
    draftStart = null; draftEnd = null
    annotationError = ""
    if (identity && !annotationProcess.running) {
      annotationProcess.command = [Quickshell.env("HOME") + "/.config/quickshell/bar/modules/battery-threshold-annotations.py", "get", identity]
      annotationProcess.running = true
    }
  }
  onMatchedBatteryChanged: {
    if ((matchedBattery?.identity ?? "") !== annotationIdentity) {
      hardwareStart.value = matchedBattery?.start?.value ?? 0; hardwareEnd.value = matchedBattery?.end?.value ?? 0
      noteStart.value = matchedBattery?.start?.value ?? 0; noteEnd.value = matchedBattery?.end?.value ?? 0
    }
    loadAnnotation()
  }
  function saveAnnotation(): void {
    if (!annotationIdentity || annotationProcess.running || !annotationChanged) return
    const clear = draftStart === null && draftEnd === null
    const args = [Quickshell.env("HOME") + "/.config/quickshell/bar/modules/battery-threshold-annotations.py", clear ? "clear" : "set", annotationIdentity]
    if (typeof draftStart === "number") args.push("--start", String(draftStart))
    if (typeof draftEnd === "number") args.push("--end", String(draftEnd))
    annotationError = ""
    annotationProcess.command = args
    annotationProcess.running = true
  }
  function applyThresholds(): void {
    if (!matchedBattery || action.running) return
    error = ""
    if (sample.running) staleSample = true
    action.command = [Quickshell.env("HOME") + "/.config/quickshell/bar/modules/battery-controls.py", "hardware-thresholds", matchedBattery.id, root.startChanged ? String(hardwareStart.value) : "-", root.endChanged ? String(hardwareEnd.value) : "-"]
    action.running = true
  }

  function refresh(): void {
    if (sample.running || action.running) { refreshQueued = true; return }
    refreshQueued = false
    staleSample = false
    sample.running = true
  }
  function run(kind: string, value: string): void {
    if (action.running) return
    error = ""
    if (sample.running) staleSample = true
    if (kind === "profile") pendingProfile = value
    else { pendingKind = kind; pendingValue = value === "true" }
    if (kind === "idle" && idleSample.running) staleIdleSample = true
    action.command = kind === "idle" ? ["systemctl", "--user", value === "true" ? "start" : "stop", "idle-inhibit.service"] : [Quickshell.env("HOME") + "/.config/quickshell/bar/modules/battery-controls.py", kind, value]
    action.running = true
  }
  function estimate(seconds: real): string {
    if (seconds <= 0) return "Estimate unavailable"
    const minutes = Math.max(1, Math.round(seconds / 60))
    return `${Math.floor(minutes / 60)}h ${minutes % 60}m ${batteryState === UPowerDeviceState.Charging ? "until full" : "remaining"}`
  }

  function refreshIdle(): void {
    if (idleSample.running || (action.running && pendingKind === "idle")) { idleRefreshQueued = true; return }
    idleRefreshQueued = false
    staleIdleSample = false
    idleSample.running = true
  }

  onVisibleChanged: if (visible) { refresh(); refreshIdle(); content.forceActiveFocus() } else configuring = false
  color: "transparent"
  grabFocus: true
  implicitWidth: 360
  implicitHeight: Math.ceil(content.implicitHeight + 28)

  Process {
    id: sample
    command: [Quickshell.env("HOME") + "/.config/quickshell/bar/modules/battery-controls.py"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          if (root.staleSample || action.running) return
          if (JSON.stringify(root.profiles) !== JSON.stringify(data.profiles ?? [])) root.profiles = data.profiles ?? []
          root.powerData = data
          root.pendingProfile = ""
          if (root.pendingKind !== "idle") { root.pendingKind = ""; root.pendingValue = null }
        } catch (e) { root.error = "Could not read power status" }
      }
    }
    onExited: (code, status) => {
      if ((code !== 0 || status !== 0) && !root.staleSample) { root.pendingProfile = ""; if (root.pendingKind !== "idle") root.pendingKind = ""; root.error = "Could not read power status" }
      if (root.refreshQueued && !action.running) Qt.callLater(root.refresh)
    }
  }
  Process {
    id: idleSample
    command: ["systemctl", "--user", "show", "idle-inhibit.service", "--property=ActiveState", "--value"]
    stdout: StdioCollector { id: idleOutput }
    onExited: (code, status) => {
      if (!root.staleIdleSample && !(action.running && root.pendingKind === "idle")) {
        const state = code === 0 && status === 0 ? idleOutput.text.trim() : ""
        root.idleState = state === "active" ? true : state === "inactive" || state === "failed" ? false : null
        if (root.pendingKind === "idle") { root.pendingKind = ""; root.pendingValue = null }
      }
      if (root.idleRefreshQueued && !(action.running && root.pendingKind === "idle")) Qt.callLater(root.refreshIdle)
    }
  }
  Process {
    id: action
    stderr: StdioCollector { id: actionError }
    onExited: (code, status) => {
      if (code !== 0 || status !== 0) { root.pendingProfile = ""; root.pendingKind = ""; root.error = actionError.text.trim() || "Power control failed" }
      Qt.callLater(root.refresh)
      Qt.callLater(root.refreshIdle)
    }
  }
  Process {
    id: annotationProcess
    property string requestedIdentity: ""
    onStarted: requestedIdentity = root.annotationIdentity
    stdout: StdioCollector {
      onStreamFinished: {
        if (annotationProcess.requestedIdentity !== root.annotationIdentity) return
        try {
          root.annotation = JSON.parse(text)
          root.draftStart = root.annotation?.start ?? null
          root.draftEnd = root.annotation?.end ?? null
          noteStart.value = root.annotation?.start ?? root.matchedBattery?.start?.value ?? 0
          noteEnd.value = root.annotation?.end ?? root.matchedBattery?.end?.value ?? 0
        } catch (e) { root.annotationError = "Could not read annotation" }
      }
    }
    stderr: StdioCollector { id: annotationStderr }
    onExited: (code, status) => {
      if (annotationProcess.requestedIdentity !== root.annotationIdentity) { root.annotationIdentity = ""; root.loadAnnotation(); return }
      if (code !== 0 || status !== 0) root.annotationError = annotationStderr.text.trim() || "Annotation failed"
    }
  }
  Process {
    id: profileMonitor
    running: root.visible
    command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.UPower.PowerProfiles", "--object-path", "/org/freedesktop/UPower/PowerProfiles"]
    stdout: SplitParser { onRead: data => { if (data.includes("org.freedesktop.DBus.Properties.PropertiesChanged") || data.includes("is owned by")) root.refresh() } }
  }
  Timer { interval: 3000; running: root.visible; repeat: true; onTriggered: { root.refresh(); root.refreshIdle() } }


  Rectangle {
    anchors.fill: parent
    radius: 8
    color: "#1e1e2e"
    border.color: "#585b70"
    ColumnLayout {
      id: content
      x: 14; y: 14
      width: parent.width - 28
      height: implicitHeight
      spacing: 9
      focus: true
      Keys.onEscapePressed: { if (root.configuring) root.configuring = false; else root.visible = false }
      ColumnLayout {
      visible: !root.configuring
      Layout.fillWidth: true
      spacing: 9
      Text { text: "BATTERY"; color: "#cdd6f4"; font.family: "Monaspace Krypton"; font.bold: true; font.pixelSize: 15 }
      RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 3
          Text {
            text: root.batteryState === 5 ? (root.powerData.externalPower === true ? "Plugged in · Not charging" : "Not charging") : ({1: "Charging", 2: "Discharging", 3: "Empty", 4: "Fully charged", 6: "Pending discharge"})[root.batteryState] || "Unknown"
            color: "#cdd6f4"; font.family: "Monaspace Krypton"; font.pixelSize: 12
          }
          Text {
            Layout.fillWidth: true
            visible: root.batteryState === 5 && root.powerData.thresholdEnabled === true
            text: "Charge preservation may be limiting charging"
            color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 10; wrapMode: Text.Wrap
          }
          RowLayout {
            spacing: 5
            Text {
              text: root.batteryState === 1 || root.batteryState === 2 ? root.estimate(root.batterySeconds) : root.batteryState === 4 ? "No estimate needed" : "Estimate unavailable for this state"
              color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 10
            }
            Text {
              visible: (root.batteryState === 1 || root.batteryState === 2) && typeof root.watts === "number"
              text: "·"
              color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 10
            }
            Components.NerdIcon {
              visible: (root.batteryState === 1 || root.batteryState === 2) && typeof root.watts === "number"
              glyph: root.batteryState === 1 ? Components.NerdGlyphs.charging : Components.NerdGlyphs.plugDischarging
              iconSize: 11; color: "#a6adc8"
            }
            Text {
              visible: (root.batteryState === 1 || root.batteryState === 2) && typeof root.watts === "number"
              text: visible ? `${root.watts.toFixed(1)} W` : ""
              color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 10
            }
          }
        }
      }
      RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
          Layout.fillWidth: true; Layout.preferredHeight: 6
          radius: 3; color: "#585b70"
          Rectangle {
            visible: root.powerData.thresholdEnabled === true && typeof root.endLimit === "number" && root.endLimit >= 0 && root.endLimit <= 100
            x: parent.width * (visible ? root.endLimit / 100 : 1)
            width: parent.width - x; height: parent.height; color: "transparent"
            clip: true
            Repeater {
              model: Math.max(0, Math.ceil((parent.width - 1) / 7))
              Rectangle {
                required property int index
                x: index * 7 - 3; y: -3
                width: 2; height: 12
                rotation: 35; color: "#89b4aa"
              }
            }
          }
          Rectangle {
            width: parent.width * root.charge
            height: parent.height; radius: 3; color: root.chargeColor
          }
          Rectangle {
            visible: root.powerData.thresholdEnabled === true && typeof root.endLimit === "number" && root.endLimit >= 0 && root.endLimit <= 100
            x: Math.max(0, Math.min(parent.width - width, parent.width * root.endLimit / 100 - width / 2))
            width: 2; height: parent.height
            color: "#89b4aa"
          }
        }
        Text {
          text: `${Math.round((root.battery?.percentage ?? 0) * 100)}%`
          color: root.chargeColor; font.family: "Monaspace Krypton"; font.pixelSize: 16; font.bold: true
        }
      }
      Text {
        visible: typeof root.health === "number" || typeof root.powerData.cycles === "number"
        text: [typeof root.health === "number" ? `Battery health: ${root.health.toFixed(0)}%` : "", typeof root.powerData.cycles === "number" ? `${root.powerData.cycles} cycles` : ""].filter(Boolean).join(" · ")
        color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 10
      }
      Text { text: "POWER PROFILE"; color: "#fab387"; font.family: "Monaspace Krypton"; font.pixelSize: 11; font.bold: true; Layout.topMargin: 3 }
      Rectangle {
        Layout.fillWidth: true; Layout.preferredHeight: 36
        radius: 6; color: "#181825"
        RowLayout {
          anchors.fill: parent; anchors.margins: 3; spacing: 3
          Text {
            visible: root.profiles.length === 0
            Layout.leftMargin: 7
            text: "Unavailable"; color: "#a6adc8"; font.family: "Monaspace Krypton"; font.pixelSize: 11
          }
          Repeater {
            model: root.profiles
            delegate: Button {
              id: profileButton
              required property string modelData
              readonly property bool selected: (root.pendingProfile || (root.profiles.includes(root.powerData.activeProfile) ? root.nativeProfile : "")) === modelData
              Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
              padding: 3; hoverEnabled: true
              text: modelData === "power-saver" ? "Saver" : modelData === "balanced" ? "Balanced" : modelData === "performance" ? "Performance" : modelData
              enabled: !action.running && root.pendingProfile === "" && root.pendingKind === ""
              background: Rectangle {
                radius: 4
                color: profileButton.selected ? "#45475a" : profileButton.hovered ? "#313244" : "transparent"
                border.width: profileButton.visualFocus ? 1 : 0; border.color: "#fab387"
              }
              contentItem: Item {
                RowLayout {
                  anchors.centerIn: parent
                  spacing: 3
                  Components.NerdIcon {
                    glyph: profileButton.modelData === "power-saver" ? Components.NerdGlyphs.batteryFull : profileButton.modelData === "performance" ? Components.NerdGlyphs.fire : Components.NerdGlyphs.cpu
                    color: profileButton.selected ? "#fab387" : "#a6adc8"
                    iconSize: 12
                  }
                  Text {
                    text: profileButton.text
                    color: profileButton.selected ? "#fab387" : "#a6adc8"
                    font.family: "Monaspace Krypton"; font.pixelSize: 10; font.bold: true
                    verticalAlignment: Text.AlignVCenter
                  }
                }
              }
              onClicked: if (!selected) root.run("profile", modelData)
            }
          }
        }
      }
      Text {
        Layout.fillWidth: true
        visible: !!root.powerData.performanceDegraded
        text: visible ? `Performance degraded: ${root.powerData.performanceDegraded}` : ""
        color: "#f9e2af"; font.family: "Monaspace Krypton"; font.pixelSize: 10; wrapMode: Text.Wrap
      }
      Text { text: "CONTROLS"; color: "#fab387"; font.family: "Monaspace Krypton"; font.pixelSize: 11; font.bold: true; Layout.topMargin: 3 }
      Repeater {
        model: 2
        delegate: RowLayout {
          id: toggleRow
          required property int index
          Layout.fillWidth: true
          Button {
          id: toggleButton
          readonly property int index: toggleRow.index
          readonly property string label: index === 0 ? "Charge preservation" : "Idle inhibitor"
          readonly property string kind: index === 0 ? "threshold" : "idle"
          readonly property var value: root.pendingKind === kind ? root.pendingValue : index === 0 ? root.powerData.thresholdEnabled : root.idleState
          readonly property bool available: index === 0 ? root.powerData.thresholdSupported === true && typeof value === "boolean" : typeof value === "boolean"
          Layout.fillWidth: true; Layout.preferredHeight: 38
          padding: 10; hoverEnabled: true
          enabled: toggleButton.available && !action.running && root.pendingProfile === "" && root.pendingKind === ""
          Accessible.name: toggleButton.label + ": " + (toggleButton.available ? (toggleButton.value ? "On" : "Off") : "Unavailable")
          background: Rectangle {
            radius: 5
            color: toggleButton.enabled && toggleButton.hovered ? "#45475a" : "#313244"
            border.width: toggleButton.visualFocus || (toggleButton.available && toggleButton.value) ? 1 : 0; border.color: "#fab387"
          }
          contentItem: RowLayout {
            Text {
              Layout.fillWidth: true
              text: toggleButton.label
              color: toggleButton.available ? "#cdd6f4" : "#7f849c"
              font.family: "Monaspace Krypton"; font.pixelSize: 11
              elide: Text.ElideRight
            }
            Text {
              text: toggleButton.available ? (toggleButton.value ? "ON" : "OFF") : "UNAVAILABLE"
              color: !toggleButton.available ? "#7f849c" : toggleButton.value ? "#a6e3a1" : "#a6adc8"
              font.family: "Monaspace Krypton"; font.pixelSize: 10; font.bold: true
            }
          }
          onClicked: root.run(toggleButton.kind, toggleButton.value ? "false" : "true")
          }
          PopupButton {
            visible: toggleRow.index === 0
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            glyph: Components.NerdGlyphs.settings
            Accessible.name: "Configure charge thresholds"
            onClicked: root.configuring = true
          }
        }
      }
      }
      ColumnLayout {
        visible: root.configuring
        Layout.fillWidth: true
        RowLayout {
          Layout.fillWidth: true
          PopupButton { glyph: Components.NerdGlyphs.back; Accessible.name: "Back to battery"; onClicked: root.configuring = false }
          Text { text: "CHARGE THRESHOLDS"; color: "#cdd6f4"; font.family: "Monaspace Krypton"; font.bold: true; font.pixelSize: 15 }
        }
        Text { text: "HARDWARE THRESHOLDS"; color: "#fab387"; font.pixelSize: 11; font.bold: true }
        Text {
          Layout.fillWidth: true; wrapMode: Text.Wrap
          text: root.matchedBattery ? `Battery ${root.matchedBattery.id} · reported hardware values` : "Battery identity is ambiguous or unavailable; hardware controls disabled."
          color: "#a6adc8"; font.pixelSize: 10
        }
        ThresholdSlider { id: hardwareStart; label: "Start"; value: root.matchedBattery?.start?.value ?? 0; status: !root.matchedBattery?.start?.supported ? "unsupported" : typeof root.matchedBattery?.start?.value !== "number" ? "unreadable" : !root.matchedBattery?.start?.writable ? `${value}% · read-only` : ""; enabled: root.matchedBattery?.start?.writable === true && typeof root.matchedBattery?.start?.value === "number" && !action.running }
        ThresholdSlider { id: hardwareEnd; label: "End"; value: root.matchedBattery?.end?.value ?? 0; status: !root.matchedBattery?.end?.supported ? "unsupported" : typeof root.matchedBattery?.end?.value !== "number" ? "unreadable" : !root.matchedBattery?.end?.writable ? `${value}% · read-only` : ""; enabled: root.matchedBattery?.end?.writable === true && typeof root.matchedBattery?.end?.value === "number" && !action.running }
        RowLayout {
          Layout.fillWidth: true
          Text { Layout.fillWidth: true; text: root.startChanged || root.endChanged ? "Unsaved hardware changes" : "Hardware values unchanged"; color: "#a6adc8"; font.pixelSize: 10 }
          PopupButton { text: "Apply"; enabled: !action.running && (root.startChanged || root.endChanged); onClicked: root.applyThresholds() }
        }
        Text { text: "DISPLAY-ONLY ANNOTATIONS"; color: "#fab387"; font.pixelSize: 11; font.bold: true; Layout.topMargin: 5 }
        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: root.annotationIdentity ? "Display overrides do not change hardware. Unset values use reported thresholds." : "Unavailable: a unique vendor, model and serial are required."; color: "#a6adc8"; font.pixelSize: 10 }
        ThresholdSlider {
          id: noteStart; label: "Start"; enabled: !!root.annotationIdentity && !annotationProcess.running
          status: root.draftStart === null ? "Unset" : `${Math.round(value)}%`
          resetVisible: root.draftStart !== null
          onMoved: root.draftStart = value
          onResetRequested: { root.draftStart = null; value = root.matchedBattery?.start?.value ?? 0 }
        }
        ThresholdSlider {
          id: noteEnd; label: "End"; enabled: !!root.annotationIdentity && !annotationProcess.running
          status: root.draftEnd === null ? "Unset" : `${Math.round(value)}%`
          resetVisible: root.draftEnd !== null
          onMoved: root.draftEnd = value
          onResetRequested: { root.draftEnd = null; value = root.matchedBattery?.end?.value ?? 0 }
        }
        RowLayout {
          Layout.fillWidth: true
          Text { Layout.fillWidth: true; text: root.annotationChanged ? "Unsaved display changes" : "Display overrides saved"; color: "#a6adc8"; font.pixelSize: 10 }
          PopupButton { text: "Save"; enabled: !!root.annotationIdentity && !annotationProcess.running && root.annotationChanged; onClicked: root.saveAnnotation() }
        }
        Text { Layout.fillWidth: true; visible: text !== ""; text: root.annotationError; color: "#f38ba8"; font.pixelSize: 10; wrapMode: Text.Wrap }
      }
      Text { Layout.fillWidth: true; visible: text !== ""; text: root.error; color: "#f38ba8"; font.family: "Monaspace Krypton"; font.pixelSize: 10; wrapMode: Text.Wrap }
    }
  }
}
