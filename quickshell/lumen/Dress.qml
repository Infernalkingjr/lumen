import QtQuick

// What the style that's on draws on a button or a card: nothing at all without one.
// It goes before what's written on the thing.
//   Dress { kind: "button"; fill: color; down: mouse.pressed; on: primary }     kind: button | switch | tile | round | slider | row | card | note
Loader {
    id: d
    property string kind
    property bool down: false
    property bool on: false
    property color tone: Theme.accent
    property real value: 0           // a slider's
    property color fill              // what the thing is filled with: an edge that draws a shadow paints that over it again
    anchors.fill: parent
    active: Theme.win98 ? kind === "button" || kind === "switch" : Theme.style !== ""
    source: !active || !Theme.win98 && !Theme.wears.edge ? "" : "extras/" + (Theme.win98 ? "Bevel.qml" : Theme.wears.edge)
    onLoaded: if (Theme.win98) item.down = Qt.binding(() => d.down || d.kind === "switch"); else item.d = d
}
