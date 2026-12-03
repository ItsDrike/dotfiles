pragma ComponentBehavior: Bound

import Quickshell.Services.Pipewire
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

  function adjustVolume(node: PwNode, event: WheelEvent): void {
    if (!node?.audio || event.angleDelta.y === 0)
      return

    const step = event.angleDelta.y / 120 * 0.02
    node.audio.volume = Math.max(0, Math.min(Math.max(1, node.audio.volume), node.audio.volume + step))
  }

  Components.WidgetClickable {
    id: mic
    visible: root.source !== null
    wheelEnabled: true
    Layout.fillHeight: true
    onClicked: {
      if (root.source?.audio)
        root.source.audio.muted = !root.source.audio.muted
    }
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
    visible: root.sink !== null
    wheelEnabled: true
    Layout.fillHeight: true
    onClicked: {
      if (root.sink?.audio)
        root.sink.audio.muted = !root.sink.audio.muted
    }
    onWheel: event => root.adjustVolume(root.sink, event)

    RowLayout {
      spacing: 4

      Components.NerdIcon {
        readonly property real volume: root.sink?.audio?.volume ?? 0
        glyph: root.sink?.audio?.muted ? Components.NerdGlyphs.speakerMuted
          : volume < 1 / 3 ? Components.NerdGlyphs.speakerLow
          : volume < 2 / 3 ? Components.NerdGlyphs.speakerMedium
          : Components.NerdGlyphs.speakerHigh
        color: root.iconColor
        iconSize: 13
        Layout.fillHeight: true
      }

      Components.BarText {
        text: `${Math.round((root.sink?.audio?.volume ?? 0) * 100)}%`
        Layout.fillHeight: true
      }
    }
  }
}
