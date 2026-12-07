pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.UPower
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.components as Components
import "BatteryStatus.js" as BatteryStatus

Components.WidgetClickable {
  id: root

  onClicked: popup.visible = !popup.visible
  onBatteryChanged: if (battery === null) popup.visible = false
  property var popup: BatteryPopup {
    battery: root.battery
    anchor {
      item: root
      edges: Edges.Bottom
      gravity: Edges.Bottom
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
    }
  }

  readonly property var battery: UPower.devices.values.find(device => device.ready && device.isLaptopBattery && device.isPresent) ?? null
  readonly property int percent: Math.round((battery?.percentage ?? 0) * 100)
  readonly property bool charging: battery?.state === UPowerDeviceState.Charging
  readonly property bool discharging: battery?.state === UPowerDeviceState.Discharging || battery?.state === UPowerDeviceState.Empty
  readonly property bool low: (discharging && percent <= 20) || (charging && percent <= 15)
  readonly property bool critical: discharging && percent <= 15
  readonly property bool urgent: discharging && percent <= 5
  property real warningOpacity: 1
  property var externalPower: null
  readonly property string status: BatteryStatus.status(critical, charging, discharging, externalPower)
  readonly property color batteryColor: critical ? "#f38ba8" : (UPower.onBattery ? "#fab387" : "#a6e3a1")
  readonly property var batteryIcons: [
    Components.NerdGlyphs.batteryEmpty, Components.NerdGlyphs.battery10,
    Components.NerdGlyphs.battery20, Components.NerdGlyphs.battery30,
    Components.NerdGlyphs.battery40, Components.NerdGlyphs.battery50,
    Components.NerdGlyphs.battery60, Components.NerdGlyphs.battery70,
    Components.NerdGlyphs.battery80, Components.NerdGlyphs.batteryFull
  ]

  visible: battery !== null
  onCriticalChanged: {
    if (!critical)
      warningOpacity = 1
  }

  property Process powerSample: Process {
    id: powerSample
    // Re-enumerate each time so adapter hotplug and failed reads cannot leave stale state.
    command: ["sh", "-c", "for d in /sys/class/power_supply/*; do [ -e \"$d\" ] || continue; if ! read -r type < \"$d/type\"; then printf '?\\n'; continue; fi; case \"$type\" in Battery) continue;; esac; if [ -e \"$d/online\" ]; then if read -r online < \"$d/online\"; then printf '%s\\n' \"$online\"; else printf '?\\n'; fi; fi; done"]
    stdout: StdioCollector { onStreamFinished: root.externalPower = BatteryStatus.externalPower(text) }
    onExited: function(exitCode, exitStatus) { if (exitCode !== 0 || exitStatus !== 0) root.externalPower = null }
    Component.onCompleted: running = true
  }

  property Timer powerTimer: Timer {
    interval: 2000
    running: root.battery !== null
    repeat: true
    onTriggered: { if (!powerSample.running) powerSample.running = true }
  }

  Rectangle {
    implicitWidth: content.implicitWidth + 8
    implicitHeight: content.implicitHeight
    color: root.urgent ? Qt.rgba(243 / 255, 139 / 255, 168 / 255, (96 + 80 * (root.warningOpacity - 0.25) / 0.75) / 255) : root.critical ? "#60f38ba8" : root.low ? "#30fab387" : "transparent"
    radius: 5

    SequentialAnimation {
      running: root.critical
      loops: Animation.Infinite
      NumberAnimation { target: root; property: "warningOpacity"; to: 0.25; duration: 750 }
      NumberAnimation { target: root; property: "warningOpacity"; to: 1; duration: 750 }
    }

    RowLayout {
      id: content
      anchors.centerIn: parent
      spacing: 4

      Components.NerdIcon {
        id: statusIcon
        visible: root.status !== ""
        glyph: root.status === "warning" ? Components.NerdGlyphs.warning : root.status === "charging" ? Components.NerdGlyphs.charging : Components.NerdGlyphs.plug
        color: root.status === "plugDischarging" ? "#fab387" : root.batteryColor
        iconSize: 13
        Layout.fillHeight: true
        opacity: root.critical ? root.warningOpacity : 1
      }

      Components.NerdIcon {
        glyph: root.batteryIcons[Math.max(0, Math.min(9, Math.floor(root.percent / 10)))]
        color: root.batteryColor
        iconSize: 13
        Layout.leftMargin: statusIcon.visible ? -2 : 0
        Layout.fillHeight: true
      }

      Components.BarText {
        text: `${root.percent}%`
        color: root.critical ? "#f38ba8" : "#cdd6f4"
        Layout.fillHeight: true
      }
    }
  }
}
