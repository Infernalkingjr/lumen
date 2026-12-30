import QtQuick
import ".."

// Several widgets in one place: scroll, or click a dot. Right-click another widget to put it on here
Item {
    id: s
    signal typing(bool on)
    readonly property var list: Desktop.stack.filter(id => Desktop.isOn(id) && Desktop.all.some(w => w.id === id))
    property int at: 0
    readonly property string now: list[Math.min(at, list.length - 1)] ?? ""
    property string shown: ""        // what's loaded. It changes while the old one is out of sight
    property int way: 1
    implicitWidth: 288; implicitHeight: Math.max(64, body.item?.implicitHeight ?? 0) + (list.length > 1 ? 18 : 0)
    clip: true
    Behavior on implicitHeight { NumberAnimation { duration: Theme.ms(220); easing.type: Easing.OutCubic } }
    function go(i) { const n = list.length; if (n < 2) return; way = i > at ? 1 : -1; at = (i + n) % n }
    onListChanged: if (at >= list.length) at = Math.max(0, list.length - 1)
    onNowChanged: if (!shown || !now) shown = now; else turn.restart()
    Component.onCompleted: shown = now
    SequentialAnimation {
        id: turn
        ParallelAnimation { NumberAnimation { target: body; property: "y"; to: -26 * s.way; duration: Theme.ms(110); easing.type: Easing.InCubic } NumberAnimation { target: body; property: "opacity"; to: 0; duration: Theme.ms(110) } }
        ScriptAction { script: { s.shown = s.now; body.y = 26 * s.way } }
        ParallelAnimation { NumberAnimation { target: body; property: "y"; to: 0; duration: Theme.ms(190); easing.type: Easing.OutCubic } NumberAnimation { target: body; property: "opacity"; to: 1; duration: Theme.ms(190) } }
    }
    Loader {
        id: body
        width: 288
        source: s.shown ? Qt.resolvedUrl("../" + Desktop.file(s.shown, "card")) : ""
        Binding { target: body.item; when: s.shown.startsWith("app:") && body.item !== null; property: "app"; value: s.shown.slice(4) }
        Binding { target: body.item; when: !s.shown.startsWith("app:") && body.item?.wid !== undefined; property: "wid"; value: s.shown }
        Connections { target: body.item; ignoreUnknownSignals: true; function onTyping(on) { s.typing(on) } }
    }
    Column {
        visible: !s.list.length; anchors.verticalCenter: parent.verticalCenter; width: parent.width; spacing: 3
        Label { text: "An empty stack"; font.weight: Font.DemiBold }
        Label { width: parent.width; text: "Right-click another widget to put it on here"; color: Theme.subtext; font.pixelSize: 11; wrapMode: Text.Wrap }
    }
    Row {
        visible: s.list.length > 1; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } spacing: 6; height: 8
        Repeater { model: s.list.length; Rectangle { required property int index; width: index === s.at ? 16 : 6; height: 6; radius: Theme.r(3); color: index === s.at ? Theme.accent : Theme.alpha(Theme.text, 0.25); Behavior on width { NumberAnimation { duration: Theme.ms(160) } }
                   MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: s.go(parent.index) } } }
    }
    // a touchpad sends many small steps: one page for each 120, and then a moment of rest
    WheelHandler {
        id: wheel
        property real sum: 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => { if (rest.running) return; sum += e.angleDelta.y; if (Math.abs(sum) >= 120) { s.go(s.at + (sum < 0 ? 1 : -1)); sum = 0; rest.restart() } else calm.restart() }
        property Timer rest_: Timer { id: rest; interval: 220 }
        property Timer calm_: Timer { id: calm; interval: 400; onTriggered: wheel.sum = 0 }
    }
}
