import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "formulas.js" as Sheet

// The unit circle, and the formulas you'd have on a sheet of paper
ColumnLayout {
    id: p
    property int at: 1               // which angle
    property bool circle: true
    property string find: ""
    readonly property var a: Sheet.CIRCLE[at]
    spacing: 12
    ToolHead {
        title: p.circle ? "Unit circle" : "Formulas"; about: p.circle ? "Point at an angle" : "Click one to copy it"
        PillButton { implicitHeight: 30; text: "Unit circle"; primary: p.circle; onClicked: p.circle = true }
        PillButton { implicitHeight: 30; text: "Formulas"; primary: !p.circle; onClicked: { p.circle = false; look.input.forceActiveFocus() } }
    }
    RowLayout {
        visible: p.circle; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 20
        Canvas {
            id: c
            Layout.fillHeight: true; Layout.preferredWidth: 470
            readonly property real r: Math.min(width, height) / 2 - 46
            readonly property string look: [p.at, Theme.text, Theme.accent, width, height].join()
            onLookChanged: requestPaint()
            onPaint: {
                const g = getContext("2d"), x = width / 2, y = height / 2; g.reset(); if (r < 20) return;
                const line = (a, b, d, e, ink, w) => { g.strokeStyle = ink; g.lineWidth = w; g.beginPath(); g.moveTo(a, b); g.lineTo(d, e); g.stroke() };
                line(x - r - 14, y, x + r + 14, y, Theme.alpha(Theme.text, 0.25), 1); line(x, y - r - 14, x, y + r + 14, Theme.alpha(Theme.text, 0.25), 1);
                g.strokeStyle = Theme.alpha(Theme.text, 0.5); g.lineWidth = 2; g.beginPath(); g.arc(x, y, r, 0, 6.2832); g.stroke();
                const t = p.a.deg * Math.PI / 180, ex = x + r * Math.cos(t), ey = y - r * Math.sin(t);
                g.fillStyle = Theme.alpha(Theme.accent, 0.18); g.beginPath(); g.moveTo(x, y); g.arc(x, y, r * 0.24, 0, -t, true); g.closePath(); if (p.a.deg) g.fill();
                line(x, y, ex, ey, Theme.accent, 3); line(ex, ey, ex, y, Theme.green, 3); line(x, y, ex, y, Theme.yellow, 3);
                g.font = "600 12px '" + Theme.font + "'"; g.textAlign = "center"; g.textBaseline = "middle";
                Sheet.CIRCLE.forEach((q, i) => { const u = q.deg * Math.PI / 180, on = i === p.at; g.fillStyle = on ? Theme.accent : Theme.text; g.beginPath(); g.arc(x + r * Math.cos(u), y - r * Math.sin(u), on ? 7 : 4, 0, 6.2832); g.fill(); g.fillStyle = on ? Theme.accent : Theme.subtext; g.fillText(q.deg + "°", x + (r + 26) * Math.cos(u), y - (r + 22) * Math.sin(u)) });
            }
            MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: e => { const x = e.x - width / 2, y = height / 2 - e.y; if (Math.hypot(x, y) < 24) return; let d = Math.atan2(y, x) * 180 / Math.PI; if (d < 0) d += 360; let b = 0, far = 999; Sheet.CIRCLE.forEach((q, i) => { const m = Math.min(Math.abs(q.deg - d), 360 - Math.abs(q.deg - d)); if (m < far) { far = m; b = i } }); p.at = b } }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 14
            Item { Layout.fillHeight: true }
            Label { text: p.a.deg + "°"; font.family: Theme.big; font.pixelSize: Theme.px(44); font.weight: Font.Bold }
            Repeater {
                model: [["Radians", p.a.rad, Theme.text], ["cos", p.a.cos, Theme.yellow], ["sin", p.a.sin, Theme.green], ["tan", p.a.tan, Theme.text]]
                ColumnLayout { required property var modelData; spacing: 0; Label { text: parent.modelData[0]; color: Theme.subtext; font.pixelSize: Theme.px(12) } Label { text: parent.modelData[1]; color: parent.modelData[2]; font.pixelSize: Theme.px(22); font.weight: Font.DemiBold } }
            }
            Item { Layout.fillHeight: true }
        }
    }
    Entry { id: look; visible: !p.circle; Layout.fillWidth: true; hint: "Search: circle, log, force…"; onTyped: t => p.find = t }
    Flickable {
        visible: !p.circle; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: all.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        readonly property var found: Sheet.find(p.find)
        id: fl
        Label { anchors.centerIn: parent; visible: !fl.found.length; text: "Not on this sheet"; color: Theme.muted }
        ColumnLayout {
            id: all
            width: parent.width; spacing: 6
            Repeater {
                model: fl.found
                ColumnLayout {
                    id: g
                    required property var modelData
                    Layout.fillWidth: true; Layout.bottomMargin: 10; spacing: 3
                    Label { text: g.modelData.name; font.weight: Font.Bold; font.pixelSize: Theme.px(14); Layout.leftMargin: 4; Layout.bottomMargin: 2 }
                    Repeater {
                        model: g.modelData.list
                        Rectangle {
                            id: f
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: 40; radius: Theme.r(12); color: Theme.alpha(Theme.text, over.containsMouse ? 0.09 : 0.045)
                            Label { x: 12; width: 172; anchors.verticalCenter: parent.verticalCenter; text: f.modelData[0]; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                            Label { id: how; x: 188; width: Math.min(implicitWidth, parent.width - 196); anchors.verticalCenter: parent.verticalCenter; text: f.modelData[1]; font.pixelSize: Theme.px(15); font.weight: Font.Medium }
                            Label { anchors { left: how.right; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter } horizontalAlignment: Text.AlignRight; text: copied.running ? "Copied" : f.modelData[2]; color: copied.running ? Theme.accent : Theme.muted; font.pixelSize: Theme.px(11) }
                            Timer { id: copied; interval: 1200 }
                            MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Quickshell.clipboardText = f.modelData[1]; copied.restart() } }
                        }
                    }
                }
            }
        }
    }
}
