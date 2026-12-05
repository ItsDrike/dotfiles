pragma ComponentBehavior: Bound

import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
  id: root

  required property int deviceId
  property var profiles: []
  property int activeProfile: -1
  property string queryError: ""
  property string switchError: ""
  property bool showUnavailable: false
  signal profileChanged()
  required property Item overlayLayer
  property bool expanded: false
  readonly property alias selectorItem: selector
  readonly property alias menuItem: menu
  signal toggleRequested()
  signal closeRequested()
  readonly property var selected: profiles.find(profile => profile.index === activeProfile)

  function refresh() {
    if (!query.running) query.running = true
  }

  Component.onCompleted: refresh()

  Process {
    id: query
    command: ["pw-dump", String(root.deviceId)]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const device = JSON.parse(text).find(object => object.id === root.deviceId && object.type === "PipeWire:Interface:Device")
          const params = device.info.params
          root.queryError = ""
          root.activeProfile = params.Profile?.[0]?.index ?? -1
          root.profiles = (params.EnumProfile ?? []).map(profile => {
            const codec = profile.description?.match(/, codec ([^)]+)\)$/)?.[1]
            return {
              index: profile.index,
              name: codec || profile.description || profile.name,
              group: profile.name.startsWith("a2dp-") ? "High-quality playback" : profile.name.startsWith("headset-") ? "Headset mode (with mic)" : "Other profiles",
              available: profile.available !== "no"
            }
          })
        } catch (_) {
          root.profiles = []
          root.queryError = "Could not read device profiles."
        }
      }
    }
    onExited: code => { if (code !== 0) root.queryError = "Could not read device profiles." }
  }

  Process {
    id: changeProfile
    onExited: code => {
      if (code !== 0) root.switchError = "Could not switch device profile."
      root.refresh()
      root.profileChanged()
    }
  }

  Text {
    text: "Profile"
    color: "#cdd6f4"
    font.family: "Monaspace Krypton"
    font.pixelSize: 13
    font.bold: true
  }

  Button {
    id: selector
    Layout.fillWidth: true
    implicitHeight: 32
    enabled: root.profiles.length > 0 && !changeProfile.running
    text: root.selected ? `${root.selected.group} · ${root.selected.name}` : query.running ? "Loading profiles…" : "Choose a profile"
    Accessible.name: `Device profile: ${text}`
    onClicked: {
      if (!root.expanded) root.refresh()
      root.toggleRequested()
    }
    background: Rectangle {
      radius: 5
      color: selector.hovered || root.expanded ? "#45475a" : "#393b50"
      border.color: "#585b70"
    }
    contentItem: Item {
      Text {
        anchors.left: parent.left
        anchors.right: arrow.left
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        text: selector.text
        elide: Text.ElideRight
        color: "#cdd6f4"
        font.family: "Monaspace Krypton"
        font.pixelSize: 11
      }
      Text {
        id: arrow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.expanded ? "▲" : "▼"
        color: "#fab387"
        font.pixelSize: 10
      }
    }
  }

  DropdownMenu {
    id: menu
    selector: selector
    overlayLayer: root.overlayLayer
    visible: root.expanded
    onCloseRequested: root.closeRequested()
    content: Repeater {
      model: root.profiles
      delegate: ColumnLayout {
        id: row
        required property int index
        required property var modelData
        Layout.fillWidth: true
        visible: row.modelData.available || root.showUnavailable || row.modelData.index === root.activeProfile
        Layout.preferredHeight: visible ? implicitHeight : 0
        spacing: 0

        Text {
          visible: row.index === 0 || root.profiles[row.index - 1]?.group !== row.modelData.group
          text: row.modelData.group
          leftPadding: 8
          topPadding: 4
          bottomPadding: 4
          color: "#a6adc8"
          font.family: "Monaspace Krypton"
          font.pixelSize: 10
        }
        DropdownOption {
          Layout.fillWidth: true
          active: row.modelData.index === root.activeProfile
          unavailable: !row.modelData.available
          text: row.modelData.name + (row.modelData.available ? "" : " (unavailable)")
          enabled: (row.modelData.available || root.showUnavailable) && !query.running && !changeProfile.running
          onClicked: {
            root.closeRequested()
            if (active) return
            root.switchError = ""
            changeProfile.command = ["wpctl", "set-profile", String(root.deviceId), String(row.modelData.index)]
            changeProfile.running = true
          }
        }
      }
    }
  }

  CheckBox {
    id: unavailableCheck
    text: "Show unavailable profiles"
    checked: root.showUnavailable
    onToggled: root.showUnavailable = checked
    spacing: 8
    indicator: Rectangle {
      implicitWidth: 15
      implicitHeight: 15
      x: unavailableCheck.leftPadding
      y: (unavailableCheck.height - height) / 2
      radius: 3
      color: unavailableCheck.checked ? "#a6e3a1" : "#181825"
      border.color: unavailableCheck.checked ? "#a6e3a1" : "#6c7086"
      Text {
        anchors.centerIn: parent
        text: "✓"
        visible: unavailableCheck.checked
        color: "#1e1e2e"
        font.pixelSize: 12
        font.bold: true
      }
    }
    contentItem: Text {
      leftPadding: unavailableCheck.indicator.width + unavailableCheck.spacing
      text: unavailableCheck.text
      color: "#cdd6f4"
      font.family: "Monaspace Krypton"
      font.pixelSize: 10
    }
  }

  Text {
    readonly property string error: root.switchError || root.queryError
    visible: error !== ""
    Layout.fillWidth: true
    wrapMode: Text.Wrap
    text: error
    color: "#f38ba8"
    font.pixelSize: 11
  }
}
