import QtQuick
import ".."

Row {
    id: r
    property var piece
    readonly property var here: Forum.knows("status") ? Forum.friends.filter(f => f.online) : []
    readonly property bool shown: here.length > 0
    spacing: 5
    Row {
        spacing: -6; anchors.verticalCenter: parent.verticalCenter
        Repeater { model: r.here.slice(0, 3); ForumFace { required property var modelData; name: modelData.name; size: 20 } }
    }
    Label { anchors.verticalCenter: parent.verticalCenter; visible: r.here.length > 3 || r.here.length === 1; text: r.here.length === 1 ? r.here[0].name : "+" + (r.here.length - 3); font.family: Theme.bar; font.pixelSize: Theme.barPx(12) }
    TapHandler { onTapped: if (Extras.on("friends")) Extras.toggle("friends"); else Lumen.panel = "forum" }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
