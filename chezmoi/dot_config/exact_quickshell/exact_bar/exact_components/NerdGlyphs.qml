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
  readonly property string clock: "\uf017"
  readonly property string microphone: "\uf130"
  readonly property string microphoneMuted: "\udb80\udf6d"
  readonly property string speakerLow: "\uf026"
  readonly property string speakerMedium: "\uf027"
  readonly property string speakerHigh: "\udb81\udd7e"
  readonly property string speakerMuted: "\udb81\udd81"
}
