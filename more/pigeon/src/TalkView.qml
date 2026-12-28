import QtQuick

// What's said in one of Claude's calls. The newest line stays in sight unless someone scrolled up.
ListView {
    id: talk
    property var lines: []
    property string them: ""
    property bool follow: true
    clip: true
    spacing: 12
    model: lines.length
    boundsBehavior: Flickable.StopAtBounds
    onMovementEnded: follow = atYEnd
    onContentHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
    onHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
    delegate: Column {
        id: line
        required property int index
        readonly property var data_: talk.lines[index] || { who: "", text: "" }
        width: talk.width
        spacing: 2
        Text { visible: line.data_.who !== "note"; text: line.data_.who === "claude" ? qsTr("Claude") : line.data_.who === "you" ? qsTr("You") : talk.them; textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; color: line.data_.who === "claude" ? theme.accent : win.soft; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { width: parent.width; text: line.data_.text; textFormat: Text.PlainText; color: line.data_.who === "note" ? win.soft : win.ink; font.pixelSize: line.data_.who === "note" ? 12 : 14; lineHeight: 1.2; wrapMode: Text.Wrap }
    }
}
