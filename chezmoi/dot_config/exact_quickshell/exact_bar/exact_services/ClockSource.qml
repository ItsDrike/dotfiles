pragma Singleton
import Quickshell

/*!
 * \qmltype ClockSource
 *
 * A single instance reused for any modules that require clock info.
 */
Singleton {
  readonly property date date: clock.date
  readonly property string time: Qt.formatDateTime(date, "dd MMM HH:mm")

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }
}
