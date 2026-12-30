import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// How the alarm and the nap wake you: a dark screen that turns into morning light, the backlight with it, and a soft sound that gets louder
Scope {
    id: w
    property bool dark: false        // cover the screen, with only the time on it
    property real light: 0           // 0 is night, 1 is as bright as it gets
    property bool loud: false        // it's time
    property string words            // what's written under the time
    property string until: ""        // and below it, when it's going to be
    signal stop()
    signal later()
    readonly property bool shown: dark || light > 0
    // the backlight as it was, for afterwards
    property real was: -1
    property real set: -1
    function lamp() {
        if (light > 0 && Sys.hasBrightness) { if (was < 0) was = Sys.brightness; const v = Math.max(0.05, light); if (Math.abs(v - set) > 0.03 || light === 1 && set !== 1) { set = v; Sys.setBrightness(v) } }
        else if (light === 0 && was >= 0) { Sys.setBrightness(was); was = set = -1 }
    }
    onLightChanged: { if (light > 0 && !lit) { lit = true; Lumen.dispatch('hl.dsp.dpms({ action = "enable" })') } else if (light === 0) lit = false; lamp() }
    property bool lit: false
    Component.onDestruction: if (was >= 0) Sys.setBrightness(was)
    // ---------- the sound ----------
    property int rings: 0
    onLoudChanged: { rings = 0; if (!loud) play.running = false }
    Timer { interval: 4500; repeat: true; running: w.loud; triggeredOnStart: true; onTriggered: if (!play.running) { play.command = ["pw-play", "--volume", String(Math.min(1, 0.08 + w.rings * 0.05)), "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]; w.rings++; play.running = true } }
    Process { id: play }
    // ---------- the screen ----------
    function mix(l) { const at = [[0, 0, 0, 0], [0.25, 0.16, 0.035, 0.03], [0.6, 0.86, 0.38, 0.16], [1, 1, 0.93, 0.8]]; let i = 1; while (i < 3 && l > at[i][0]) i++; const a = at[i - 1], b = at[i], f = Math.max(0, Math.min(1, (l - a[0]) / (b[0] - a[0]))); return Qt.rgba(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, 1) }
    Variants {
        model: w.shown && !Sys.locked ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData; anchors { top: true; bottom: true; left: true; right: true } color: "transparent"; exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-wakeup"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            IdleInhibitor { window: win; enabled: true }
            Rectangle {
                id: sky
                anchors.fill: parent; color: w.mix(w.light); focus: true
                Behavior on color { ColorAnimation { duration: Theme.ms(1500) } }
                Keys.onEscapePressed: w.stop()
                readonly property color ink: w.light > 0.5 ? "#3a1c0c" : "#c98a6a"
                HoverHandler { id: mouse; cursorShape: still.running ? Qt.ArrowCursor : Qt.BlankCursor; onPointChanged: still.restart() }
                Timer { id: still; interval: 4000 }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 6; opacity: w.light > 0 || still.running ? 1 : 0.45
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(600) } }
                    Label { Layout.alignment: Qt.AlignHCenter; text: Theme.time(clock.date, true); color: sky.ink; font.family: Theme.big; font.pixelSize: w.dark && !w.light ? 88 : 150; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                    Label { visible: text !== ""; Layout.alignment: Qt.AlignHCenter; text: w.words; color: sky.ink; font.pixelSize: Theme.px(18); font.weight: Font.DemiBold }
                    Label { visible: text !== "" && !w.loud; Layout.alignment: Qt.AlignHCenter; text: w.until; color: sky.ink; font.pixelSize: Theme.px(14) }
                    Row {
                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 26; spacing: 10; opacity: w.loud || still.running ? 1 : 0
                        Repeater {
                            model: w.loud ? ["I'm up", "10 more minutes"] : [w.light > 0 ? "I'm up" : "Stop"]
                            Rectangle { required property string modelData; required property int index; width: t.implicitWidth + 44; height: 48; radius: 24; color: Qt.rgba(sky.ink.r, sky.ink.g, sky.ink.b, index ? 0.12 : 0.24); Label { id: t; anchors.centerIn: parent; text: parent.modelData; color: sky.ink; font.pixelSize: Theme.px(15); font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.index ? w.later() : w.stop() } }
                        }
                    }
                }
            }
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: w.shown }
}
