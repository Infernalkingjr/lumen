import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "stretches.js" as Moves

// Every so often one stretch, with a figure that shows it, for half a minute
Scope {
    id: root
    property int which: -1
    property int left: 0
    property int last: Math.floor(Math.random() * Moves.LIST.length)
    function start() { last = which = (last + 1) % Moves.LIST.length; left = 30 }
    UseTimer { every: Extras.opt("stretch", "every"); open: root.which >= 0; onDue: root.start() }
    Connections { target: Extras; function onAct(id) { if (id === "stretch") root.start() } }
    Timer { interval: 1000; repeat: true; running: root.which >= 0; onTriggered: if (--root.left <= 0) root.which = -1 }
    LazyLoader {
        active: root.which >= 0 && !Sys.locked
        Nudge {
            id: n
            name: "stretch"; wide: 440
            readonly property var m: Moves.LIST[root.last]
            RowLayout {
                width: parent.width; spacing: 18
                Canvas {
                    id: c
                    implicitWidth: 120; implicitHeight: 144
                    property real f: 0
                    onFChanged: requestPaint()
                    SequentialAnimation on f { running: Theme.ms(1) > 0; loops: Animation.Infinite; NumberAnimation { from: 0; to: 1; duration: 1500; easing.type: Easing.InOutSine } PauseAnimation { duration: 500 } NumberAnimation { from: 1; to: 0; duration: 1500; easing.type: Easing.InOutSine } PauseAnimation { duration: 500 } }
                    onPaint: {
                        const g = getContext("2d"), p = Moves.between(n.m.a, n.m.b, f); g.reset(); g.scale(1.2, 1.2); g.lineCap = "round"; g.lineJoin = "round";
                        const line = (l, w, ink) => { g.strokeStyle = ink; g.lineWidth = w; g.beginPath(); l.forEach((k, i) => i ? g.lineTo(p[k][0], p[k][1]) : g.moveTo(p[k][0], p[k][1])); g.stroke() };
                        g.fillStyle = Theme.alpha(Theme.text, 0.1); g.beginPath(); g.ellipse(26, 112, 48, 6); g.fill();
                        line(["neck", "hip"], 11, Theme.accent); line(["hip", "kl", "fl"], 7, Theme.text); line(["hip", "kr", "fr"], 7, Theme.text); line(["neck", "el", "hl"], 6, Theme.accent); line(["neck", "er", "hr"], 6, Theme.accent);
                        g.fillStyle = Theme.text; g.beginPath(); g.arc(p.head[0], p.head[1], 8.5, 0, 6.2832); g.fill();
                    }
                }
                ColumnLayout {
                    spacing: 4; Layout.fillWidth: true
                    Label { text: n.m.name; font.pixelSize: Theme.px(18); font.weight: Font.Bold; Layout.fillWidth: true }
                    Label { text: n.m.about; color: Theme.subtext; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    RowLayout { Layout.topMargin: 10; spacing: 8; Label { text: root.left + " s"; font.features: { "tnum": 1 }; font.weight: Font.DemiBold; color: Theme.accent; Layout.preferredWidth: 40 } PillButton { text: "Another"; onClicked: root.start() } PillButton { text: "Skip"; onClicked: root.which = -1 } }
                }
            }
        }
    }
}
