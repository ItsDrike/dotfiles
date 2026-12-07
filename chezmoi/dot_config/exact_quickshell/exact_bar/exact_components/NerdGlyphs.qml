pragma Singleton
import Quickshell

/*!
 * \qmltype NerdGlyphs
 * \brief Glyphs from Nerd Font Mono glyphs
 *
 * Enum-like structure (a collection of string constants) that lists various glyphs
 * contained in Symbols Nerd Font Mono, which we use across the project as icons.
 *
 * See <https://www.nerdfonts.com/cheat-sheet>
 */
Singleton {
  readonly property string batteryEmpty: "\udb80\udc7a"
  readonly property string battery10: "\udb80\udc7b"
  readonly property string battery20: "\udb80\udc7c"
  readonly property string battery30: "\udb80\udc7d"
  readonly property string battery40: "\udb80\udc7e"
  readonly property string battery50: "\udb80\udc7f"
  readonly property string battery60: "\udb80\udc80"
  readonly property string battery70: "\udb80\udc81"
  readonly property string battery80: "\udb80\udc82"
  readonly property string batteryFull: "\udb80\udc79"
  readonly property string charging: "\uf0e7"
  readonly property string plug: "\uf1e6"
  readonly property string plugDischarging: "\uf063"
  readonly property string warning: "\uf071"
  readonly property string cpu: "\uf2db"
  readonly property string memory: "\uefc5"
  readonly property string keyboard: "\uf11c"
  readonly property string snowflake: "\uf2dc"
  readonly property string thermometer: "\uf2c9"
  readonly property string fire: "\uf06d"
  readonly property string clock: "\uf017"
  readonly property string calendar: "\uf073"
  readonly property string settings: "\uf013"
  readonly property string monitor: "\uf108"
  readonly property string back: "\uf060"
  readonly property string record: "\uf111"
  readonly property string stop: "\uf04d"
  readonly property string play: "\uf04b"
  readonly property string pause: "\uf04c"
  readonly property string bluetooth: "\uf293"
  readonly property string headphones: "\uf025"
  readonly property string audioDevice: "\udb81\udcc3"
  readonly property string microphone: "\uf130"
  readonly property string microphoneMuted: "\udb80\udf6d"
  readonly property string speakerQuiet: "\uf026"
  readonly property string speakerLow: "\uf027"
  readonly property string speakerMedium: "\uefcf"
  readonly property string speakerHigh: "\udb81\udd7e"
  readonly property string speakerBoost: "\uf028"
  readonly property string speakerMuted: "\udb81\udd81"
}
