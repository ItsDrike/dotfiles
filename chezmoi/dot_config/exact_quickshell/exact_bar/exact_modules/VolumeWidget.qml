pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io
import "AudioBoost.js" as AudioBoost
import QtQuick
import QtQuick.Layouts
import qs.components as Components

RowLayout {
  id: root

  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property PwNode source: Pipewire.defaultAudioSource
  readonly property color iconColor: "#fab387"
  spacing: 8

  PwObjectTracker {
    objects: [root.sink, root.source].filter(node => node !== null)
  }

  property var boostDevices: ({})
  property bool boostReady: false
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME").startsWith("/")
    ? Quickshell.env("XDG_STATE_HOME") : Quickshell.env("HOME") + "/.local/state"

  function volumeTextColor(volume: real): color {
    const percent = Math.round(volume * 100)
    const stops = [
      [100, 205, 214, 244],
      [125, 222, 191, 215],
      [150, 233, 167, 193],
      [200, 243, 145, 171],
      [500, 250, 125, 148]
    ]
    for (let i = 1; i < stops.length; i++) {
      const lower = stops[i - 1]
      const upper = stops[i]
      if (percent <= upper[0]) {
        const t = Math.max(0, (percent - lower[0]) / (upper[0] - lower[0]))
        return Qt.rgba((lower[1] + t * (upper[1] - lower[1])) / 255,
          (lower[2] + t * (upper[2] - lower[2])) / 255,
          (lower[3] + t * (upper[3] - lower[3])) / 255, 1)
      }
    }
    return "#fa7d94"
  }

  function boostCap(node: PwNode): real {
    return AudioBoost.cap(boostDevices, node)
  }

  function setBoostCap(node: PwNode, percent: int): void {
    const key = AudioBoost.key(node)
    if (!boostReady || !key || percent < 100 || percent > 500) return
    const devices = Object.assign(Object.create(null), boostDevices)
    if (percent === 100) delete devices[key]
    else devices[key] = percent
    boostDevices = devices
    boostFile.setText(JSON.stringify({ version: 1, devices: devices }, null, 2) + "\n")
  }

  FileView {
    id: boostFile
    path: root.stateHome + "/quickshell/audio-boost.json"
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      const devices = AudioBoost.parse(text())
      if (devices === null) {
        root.boostDevices = ({})
        root.boostReady = false
        console.warn("Invalid audio boost state; settings disabled to avoid overwriting it:", path)
        return
      }
      root.boostDevices = devices
      root.boostReady = true
    }
    onLoadFailed: error => {
      root.boostDevices = ({})
      root.boostReady = error === FileViewError.FileNotFound
      if (!root.boostReady) console.warn("Cannot read audio boost state; settings disabled:", path, error)
    }
    onSaveFailed: error => console.warn("Cannot save audio boost state:", path, error)
  }

  property var popup: AudioDevicesPopup {
    boostCap: node => root.boostCap(node)
    setBoostCap: (node, percent) => root.setBoostCap(node, percent)
    boostReady: root.boostReady
    anchor {
      item: root
      edges: Edges.Bottom
      gravity: Edges.Bottom
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
    }
  }

  function click(node: PwNode, event: MouseEvent): void {
    if (event.button === Qt.LeftButton) {
      if (node?.audio)
        node.audio.muted = !node.audio.muted
    } else {
      popup.visible = !popup.visible
    }
  }

  function adjustVolume(node: PwNode, event: WheelEvent): void {
    if (!node?.audio || event.angleDelta.y === 0)
      return

    const step = event.angleDelta.y / 120 * 0.02
    node.audio.volume = AudioBoost.limit(node.audio.volume, node.audio.volume + step, boostCap(node))
  }

  Components.WidgetClickable {
    id: mic
    visible: root.source !== null
    wheelEnabled: true
    Layout.fillHeight: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: event => root.click(root.source, event)
    onWheel: event => root.adjustVolume(root.source, event)

    RowLayout {
      spacing: 4

      Components.NerdIcon {
        glyph: root.source?.audio?.muted ? Components.NerdGlyphs.microphoneMuted : Components.NerdGlyphs.microphone
        color: root.iconColor
        iconSize: root.source?.audio?.muted ? 13 : 15
        Layout.fillHeight: true
      }

      Components.BarText {
        visible: mic.hovered
        text: `${Math.round((root.source?.audio?.volume ?? 0) * 100)}%`
        Layout.fillHeight: true
      }
    }
  }

  Components.WidgetClickable {
    visible: root.sink !== null || root.source === null
    wheelEnabled: true
    Layout.fillHeight: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: event => root.click(root.sink, event)
    onWheel: event => root.adjustVolume(root.sink, event)

    RowLayout {
      spacing: 4

      Components.NerdIcon {
        readonly property real volume: root.sink?.audio?.volume ?? 0
        glyph: root.sink?.audio?.muted ? Components.NerdGlyphs.speakerMuted
          : Math.round(volume * 100) > 100 ? Components.NerdGlyphs.speakerBoost
          : volume < 0.25 ? Components.NerdGlyphs.speakerQuiet
          : volume < 0.55 ? Components.NerdGlyphs.speakerLow
          : volume < 0.85 ? Components.NerdGlyphs.speakerMedium
          : Components.NerdGlyphs.speakerHigh
        color: root.iconColor
        iconSize: Math.round(volume * 100) > 100 && !root.sink?.audio?.muted ? 15 : 13
        Layout.fillHeight: true
      }

      Components.BarText {
        text: `${Math.round((root.sink?.audio?.volume ?? 0) * 100)}%`
        color: root.volumeTextColor(root.sink?.audio?.volume ?? 0)
        Layout.fillHeight: true
      }
    }
  }
}
