import QtQuick
import ".."

// A flash card: click it and it turns over
Item {
    id: f
    property string front
    property string back
    property bool turned: false
    property real size: 24
    signal clicked()
    property real turn: turned ? 1 : 0
    Behavior on turn { NumberAnimation { duration: Theme.ms(320); easing.type: Easing.InOutCubic } }
    Rectangle {
        anchors.fill: parent; radius: Theme.r(22); color: f.turn > 0.5 ? Theme.mix(Theme.bg, Theme.accent, 0.2) : Theme.surface; border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
        transform: Scale { origin.x: f.width / 2; xScale: Math.max(0.02, Math.abs(Math.cos(f.turn * Math.PI))) }
        Label { anchors { fill: parent; margins: 22 } text: f.turn > 0.5 ? f.back : f.front; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.px(f.size); font.weight: Font.DemiBold; fontSizeMode: Text.Fit; minimumPixelSize: 11 }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: f.clicked() }
}
