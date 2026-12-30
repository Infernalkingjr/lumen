import QtQuick
import QtQuick.Layouts

Rectangle {
    id: b
    property string text
    property string icon
    property bool primary: false
    property bool danger: false
    property bool busy: false
    signal clicked()
    implicitHeight: 34
    implicitWidth: row.implicitWidth + 26
    radius: Theme.r(17)
    readonly property color base: danger ? Theme.red : primary ? Theme.accent : Theme.alpha(Theme.text, 0.08)
    color: Theme.hollow && (Theme.hollow === "all" || !primary && !danger) ? Theme.alpha(Theme.text, ma.containsMouse && !primary && !danger ? 0.08 : 0) : ma.containsMouse ? Qt.lighter(base, primary || danger ? 1.1 : 1.6) : base
    readonly property color fg: primary || danger ? Theme.accentFg : Theme.text
    Behavior on color { ColorAnimation { duration: Theme.anim } }
    scale: ma.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }
    opacity: enabled ? 1 : 0.5
    Dress { kind: "button"; fill: b.color; down: ma.pressed; on: b.primary || b.danger; tone: b.danger ? Theme.red : Theme.accent }
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Icon {
            id: pic
            visible: b.icon !== "" || b.busy
            name: b.busy ? "progress_activity" : b.icon; size: 17; color: b.fg
            RotationAnimation on rotation { running: b.busy; from: 0; to: 360; loops: Animation.Infinite; duration: 900; onStopped: pic.rotation = 0 }
        }
        Label { visible: b.text !== ""; text: b.text; color: b.fg; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
