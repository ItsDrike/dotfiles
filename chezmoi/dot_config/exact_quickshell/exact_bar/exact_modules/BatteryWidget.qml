pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import qs.components as Components

Components.Widget {
  id: root

  readonly property var battery: UPower.devices.values.find(device => device.ready && device.isLaptopBattery && device.isPresent) ?? null
  readonly property int percent: Math.round((battery?.percentage ?? 0) * 100)
  readonly property bool charging: battery?.state === UPowerDeviceState.Charging
  readonly property bool discharging: battery?.state === UPowerDeviceState.Discharging || battery?.state === UPowerDeviceState.Empty
  readonly property bool critical: discharging && percent <= 15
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
      statusIcon.opacity = 1
  }

  RowLayout {
    spacing: 4

    Components.NerdIcon {
      id: statusIcon
      visible: root.critical || root.charging || (root.battery !== null && !UPower.onBattery && !root.discharging)
      glyph: root.critical ? Components.NerdGlyphs.warning : (root.charging ? Components.NerdGlyphs.charging : Components.NerdGlyphs.plug)
      color: root.batteryColor
      iconSize: 13
      Layout.fillHeight: true

      SequentialAnimation on opacity {
        running: root.critical
        loops: Animation.Infinite
        NumberAnimation { to: 0.25; duration: 600 }
        NumberAnimation { to: 1; duration: 600 }
      }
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
      Layout.fillHeight: true
    }
  }
}
