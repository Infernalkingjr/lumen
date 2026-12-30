import QtQuick
import QtQuick.Layouts

// The songs that come after this one. A click goes to it, the cross takes it out
ColumnLayout {
    id: l
    property int most: 60            // how many it shows
    property int tall: 190           // as tall as it gets, then it scrolls
    readonly property bool any: UpNext.next.length > 0
    readonly property var songs: UpNext.next.slice(0, most)
    readonly property int rest: UpNext.next.length - songs.length + UpNext.more
    spacing: 4
    Component.onCompleted: UpNext.looks++
    Component.onDestruction: UpNext.looks--
    Label { text: UpNext.old ? "This hum doesn't tell what's next" : l.any ? "Up next" : "Nothing after this"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.leftMargin: 8 }
    SmoothList {
        id: list
        visible: l.any
        Layout.fillWidth: true; implicitHeight: Math.min(contentHeight, l.tall); clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height
        rows: l.songs
        delegate: Rectangle {
            id: row
            required property var modelData
            width: ListView.view.width; height: 34; radius: Theme.r(11); color: over.hovered ? Theme.alpha(Theme.text, 0.08) : "transparent"
            HoverHandler { id: over }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: UpNext.play(row.modelData) }
            RowLayout {
                anchors { fill: parent; leftMargin: 8; rightMargin: 4 }
                spacing: 8
                Label { text: row.modelData.title; Layout.fillWidth: true; Layout.preferredWidth: 3; font.pixelSize: Theme.px(12); font.weight: Font.Medium }
                Icon { visible: row.modelData.liked; name: "favorite"; filled: true; size: 13; color: Theme.accent }
                Label { text: row.modelData.artist; Layout.fillWidth: true; Layout.preferredWidth: 2; horizontalAlignment: Text.AlignRight; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                IconButton { opacity: over.hovered ? 1 : 0; implicitWidth: 24; implicitHeight: 24; iconSize: 15; icon: "close"; onClicked: UpNext.remove(row.modelData) }
            }
        }
    }
    Label { visible: l.rest > 0; text: "and " + l.rest + " more"; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.leftMargin: 8 }
}
