import QtQuick
import ".."

// A piece of the bar. `piece` is the BarPiece it's in: it has now, live, colourful. `shown` false hides it.
Label {
    property var piece
    readonly property bool shown: text !== ""
    text: Extras.opt("words", "text")
    font.family: Theme.bar; font.pixelSize: Theme.barPx(12)
}
