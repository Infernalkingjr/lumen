import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import ".."

// A kitchen timer: turn the face with the mouse, up to an hour. The coloured part is what's left, and it gets smaller by itself
Item {
    id: w
    implicitWidth: 208; implicitHeight: 208
    property bool winding: false
    property real wound: 0           // minutes, while it's being turned
    readonly property real min: winding ? wound : Windup.left / 60
    readonly property color face: Theme.dark ? Theme.mix(Theme.bg, Theme.text, 0.06) : "#ffffff"
    Binding { target: Windup; property: "shown"; value: !Desktop.covered && !Sys.locked; restoreMode: Binding.RestoreBindingOrValue }
    Component.onDestruction: Windup.shown = false
    Rectangle {
        id: body
        anchors { fill: parent; margins: 4 } radius: width / 2; color: Theme.surface2
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.4; shadowBlur: 0.6; shadowVerticalOffset: 4 }
        Rectangle { anchors { fill: parent; margins: 7 } radius: width / 2; color: w.face }
        Shape {
            anchors { fill: parent; margins: 34 } preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1; fillColor: w.min > 0 ? Theme.accent : "transparent"; startX: 66; startY: 66
                PathAngleArc { centerX: 66; centerY: 66; radiusX: 66; radiusY: 66; startAngle: -90; sweepAngle: Math.min(359.9, w.min * 6); moveToStart: false }
                PathLine { x: 66; y: 66 }
            }
        }
        Repeater {
            model: 60
            Rectangle { required property int index; x: 100 - width / 2; y: 13; width: index % 5 ? 1.5 : 3; height: index % 5 ? 6 : 10; radius: 1; color: Theme.text; opacity: index % 5 ? 0.4 : 0.9; antialiasing: true
                        transform: Rotation { origin.x: width / 2; origin.y: 87; angle: index * 6 } }
        }
        // the knob
        Rectangle {
            anchors.centerIn: parent; width: 74; height: 74; radius: 37; color: w.face; border.width: 1; border.color: Theme.alpha(Theme.text, 0.18)
            rotation: w.min * 6
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 5; width: 4; height: 9; radius: 2; color: Windup.rang ? Theme.red : Theme.text }
        }
        Label {
            anchors.centerIn: parent; color: Windup.rang && !w.winding ? Theme.red : Theme.text; font.weight: Font.Bold; font.pixelSize: 20; font.features: { "tnum": 1 }
            text: w.winding ? Math.round(w.wound) + "" : !Windup.on ? (Windup.rang ? "Ring" : "0") : Windup.left < 60 ? ":" + String(Math.ceil(Windup.left) % 60).padStart(2, "0") : Math.ceil(Windup.left / 60)
        }
    }
    MouseArea {
        anchors.fill: parent; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor; preventStealing: true
        property real was: 0
        property bool turned: false
        function angle(e) { return Math.atan2(e.y - height / 2, e.x - width / 2) * 180 / Math.PI }
        onPressed: e => { was = angle(e); turned = false; w.wound = Windup.left / 60; w.winding = true }
        // it follows the hand around, and stops at both ends like a real one
        onPositionChanged: e => { const a = angle(e); let d = a - was; if (d > 180) d -= 360; if (d < -180) d += 360; was = a; if (Math.abs(d) > 0.2) turned = true; w.wound = Math.max(0, Math.min(60, w.wound + d / 6)) }
        onReleased: { w.winding = false; if (turned) Windup.wind(Math.round(w.wound) * 60); else Windup.rang = false }
        onCanceled: w.winding = false
        onWheel: e => Windup.wind(Math.max(0, Math.min(60, Math.round(Windup.left / 60) + (e.angleDelta.y > 0 ? 1 : -1))) * 60)
    }
}
