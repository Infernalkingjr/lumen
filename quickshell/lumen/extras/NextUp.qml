import QtQuick
import ".."

Row {
    id: r
    property var piece
    readonly property var next: { piece?.now; return Forum.soon.find(s => Forum.left(s.at, s.day) !== "over") ?? null }
    readonly property bool shown: next !== null
    spacing: 5
    Icon { anchors.verticalCenter: parent.verticalCenter; name: "event"; size: 15; filled: true; color: r.piece?.colourful ? Theme.accent : Theme.subtext }
    Label { anchors.verticalCenter: parent.verticalCenter; text: r.next ? r.next.title : ""; width: Math.min(implicitWidth, 130); font.family: Theme.bar; font.pixelSize: Theme.barPx(12) }
    Label { anchors.verticalCenter: parent.verticalCenter; text: { r.piece?.now; return r.next ? Forum.left(r.next.at, r.next.day) : "" } color: Theme.subtext; font.family: Theme.bar; font.pixelSize: Theme.barPx(12) }
    TapHandler { onTapped: { Forum.show("chat", r.next.chat); Lumen.panel = "forum" } }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
