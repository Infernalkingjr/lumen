import QtQuick
import QtQuick.Layouts
import "ThemeRules.js" as Rules

// Saturation and brightness in a square, hue in a bar, and the code to type or paste.
ColumnLayout {
    id: p
    property string value: "#808080"
    signal picked(string v)
    spacing: 10
    property real h: 0
    property real s: 0
    property real v: 0
    property string sent: ""
    // a grey has no hue, so the bar stays where it was
    function read() {
        if (value === sent) return;
        const c = Qt.color(value);
        if (c.hsvHue >= 0) h = c.hsvHue;
        s = c.hsvSaturation; v = c.hsvValue; sent = value;
    }
    onValueChanged: { read(); if (!code.activeFocus || Rules.hex(code.text) !== value) code.text = value }
    Component.onCompleted: { read(); code.text = value }
    function send() { sent = Rules.hex(Qt.hsva(h, s, v, 1).toString()); picked(sent) }

    Rectangle {
        id: square
        Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 120
        radius: Theme.r(14)
        color: Qt.hsva(p.h, 1, 1, 1)
        Rectangle { anchors.fill: parent; radius: Theme.r(14); gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#ffffffff" } GradientStop { position: 1; color: "#00ffffff" } } }
        Rectangle { anchors.fill: parent; radius: Theme.r(14); gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#ff000000" } } }
        Rectangle {
            x: p.s * parent.width - 9; y: (1 - p.v) * parent.height - 9; width: 18; height: 18; radius: Theme.r(9)
            color: p.value; border.width: 3; border.color: "white"
            Rectangle { anchors { fill: parent; margins: -1 } radius: Theme.r(10); color: "transparent"; border.width: 1; border.color: "#60000000" }
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.CrossCursor; preventStealing: true
            function at(e) { p.s = Math.max(0, Math.min(1, e.x / width)); p.v = 1 - Math.max(0, Math.min(1, e.y / height)); p.send() }
            onPressed: e => at(e)
            onPositionChanged: e => at(e)
        }
    }
    Rectangle {
        Layout.fillWidth: true; implicitHeight: 18; radius: Theme.r(9)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#ff0000" } GradientStop { position: 0.167; color: "#ffff00" } GradientStop { position: 0.333; color: "#00ff00" }
            GradientStop { position: 0.5; color: "#00ffff" } GradientStop { position: 0.667; color: "#0000ff" } GradientStop { position: 0.833; color: "#ff00ff" } GradientStop { position: 1; color: "#ff0000" }
        }
        Rectangle { x: p.h * (parent.width - 18); y: -2; width: 18; height: 22; radius: Theme.r(9); color: Qt.hsva(p.h, 1, 1, 1); border.width: 3; border.color: "white" }
        MouseArea {
            anchors { fill: parent; margins: -4 } cursorShape: Qt.PointingHandCursor; preventStealing: true
            function at(e) { p.h = Math.max(0, Math.min(0.999, (e.x - 4) / (width - 8))); p.send() }
            onPressed: e => at(e)
            onPositionChanged: e => at(e)
        }
    }
    Rectangle {
        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(18)
        color: Theme.alpha(Theme.text, 0.07)
        border.width: 1; border.color: Rules.hex(code.text) ? "transparent" : Theme.red
        TextInput {
            id: code
            anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; font.family: Theme.mono; font.pixelSize: Theme.px(13)
            selectionColor: Theme.accent; selectedTextColor: Theme.accentFg; selectByMouse: true
            maximumLength: 9; clip: true
            onTextEdited: { const c = Rules.hex(text); if (c && c !== p.value) p.picked(c) }
        }
    }
}
