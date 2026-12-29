import QtQuick

// The song's words, big, with the line that's sung in the middle.
ListView {
    id: root
    property real u: 1
    model: Song.lines; interactive: false; clip: true; spacing: 14 * u
    currentIndex: Song.now
    preferredHighlightBegin: height * 0.36; preferredHighlightEnd: height * 0.36; highlightRangeMode: ListView.StrictlyEnforceRange; highlightMoveDuration: Look.ms(480)
    highlightFollowsCurrentItem: true
    delegate: Text {
        required property int index
        required property var modelData
        readonly property int away: index - root.currentIndex
        width: root.width; text: modelData.text; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
        color: Look.text; font.family: Look.big; font.weight: Font.Bold; font.pixelSize: 38 * root.u * Look.bigScale; renderType: Text.CurveRendering
        opacity: away === 0 ? 1 : away === 1 ? 0.38 : away === -1 ? 0.2 : away === 2 ? 0.14 : 0
        scale: away === 0 ? 1 : 0.84
        Behavior on opacity { NumberAnimation { duration: Look.ms(400) } }
        Behavior on scale { NumberAnimation { duration: Look.ms(480); easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
    }
}
