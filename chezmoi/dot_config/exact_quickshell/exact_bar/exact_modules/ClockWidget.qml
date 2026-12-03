import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.components as Components
import qs.services as Services

Components.WidgetClickable {
  id: root

  onClicked: {
    calendar.visible = !calendar.visible
    if (calendar.visible) {
      calendar.resetMonth()
      calendar.focusCalendar()
    }
  }

  property var popup: CalendarPopup {
    id: calendar
    anchor {
      item: root
      edges: Edges.Bottom
      gravity: Edges.Bottom
      adjustment: PopupAdjustment.FlipX | PopupAdjustment.SlideX | PopupAdjustment.FlipY | PopupAdjustment.SlideY
    }
  }

  RowLayout {
    spacing: 4

    Components.NerdIcon {
      glyph: Components.NerdGlyphs.clock
      color: "#89b4fa"

      Layout.fillHeight: true
    }

    Components.BarText {
      text: Services.ClockSource.time

      Layout.fillHeight: true
    }
  }
}
