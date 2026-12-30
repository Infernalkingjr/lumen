import QtQuick

// A thick pill slider with an icon inside, like a phone's quick settings.
Item {
    id: s
    property real value: 0.5
    property string icon: "volume_up"
    property string text: Math.round(value * 100) + "%"
    signal moved(real v)
    signal iconClicked()
    implicitHeight: 34

    Rectangle {
        id: track
        anchors.fill: parent
        radius: Theme.r(height / 2)
        color: Theme.hollow === "all" ? "transparent" : Theme.alpha(Theme.text, 0.08)
        Rectangle {
            width: Math.max(height, parent.width * s.value)
            height: parent.height
            radius: Theme.r(height / 2)
            color: Theme.hollow === "all" ? "transparent" : Theme.accent
            Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: Motion.on ? Motion.move : Theme.ms(150); easing.type: Motion.on ? Easing.OutQuint : Easing.Linear } }
        }
    }
    Dress { kind: "slider"; value: s.value }
    Icon {
        anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
        name: s.icon; size: 19; color: Theme.accentFg; filled: true
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: s.iconClicked() }
    }
    Label {
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        text: s.text
        color: s.value > 0.85 ? Theme.accentFg : Theme.subtext
        font.pixelSize: Theme.px(12); font.features: { "tnum": 1 }
    }
    MouseArea {
        id: drag
        anchors { fill: parent; leftMargin: 40 }
        cursorShape: Qt.PointingHandCursor
        function at(x) { return Math.max(0, Math.min(1, (x + 40) / s.width)) }
        onPressed: e => s.moved(at(e.x))
        onPositionChanged: e => { if (pressed) s.moved(at(e.x)) }
        onWheel: e => s.moved(Math.max(0, Math.min(1, s.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
