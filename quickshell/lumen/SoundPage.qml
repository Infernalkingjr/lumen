import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "SoundRules.js" as Rules

// Where sound comes out, which microphone, and how loud each app is.
ColumnLayout {
    id: page
    signal back()
    property bool alone: false       // a page in the Settings window
    spacing: 8
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !(n.name ?? "").startsWith("lumen-sound"))
    readonly property var outs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var ins: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var apps: nodes.filter(n => n.isSink && n.isStream)
    PwObjectTracker { objects: page.nodes }
    function title(n) { return n.description || n.nickname || n.name }
    function pic(n) { const s = (title(n) + n.name).toLowerCase(); return /headphone|headset|airpod|buds|bluez/.test(s) ? "headphones" : /hdmi|displayport/.test(s) ? "tv" : "speaker" }
    function appName(n) { const p = n.properties ?? {}; return p["application.name"] || p["application.process.binary"] || n.description || n.name }

    SubPage { hasBack: !page.alone; title: "Sound"; hasSwitch: false; onBack: page.back() }
    component Head: Label { font.pixelSize: Theme.px(11); color: Theme.subtext; Layout.leftMargin: 6; Layout.topMargin: 4 }
    Flickable {
        Layout.fillWidth: true
        implicitHeight: Math.min(in_.implicitHeight, Extras.on("equalizer") || Extras.on("monobalance") ? 600 : 440); contentHeight: in_.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: in_
            width: parent.width; spacing: 4
            Head { text: "Apps"; visible: page.apps.length > 0 }
            Repeater {
                model: ScriptModel { values: page.apps }
                RowLayout {
                    id: a
                    required property var modelData
                    Layout.fillWidth: true; spacing: 8
                    Image { sourceSize: Qt.size(48, 48); Layout.preferredWidth: 24; Layout.preferredHeight: 24
                            source: { const p = a.modelData.properties ?? {}; return Hidden.icon(p["application.icon-name"] || p["application.process.binary"] || page.appName(a.modelData)) } }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Label { text: page.appName(a.modelData) + (a.modelData.properties?.["media.name"] ? "  ·  " + a.modelData.properties["media.name"] : ""); font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                        Slider {
                            Layout.fillWidth: true; implicitHeight: 28
                            value: a.modelData.audio.muted ? 0 : Math.min(1, a.modelData.audio.volume); icon: a.modelData.audio.muted ? "volume_off" : "volume_up"
                            onMoved: v => { a.modelData.audio.muted = false; a.modelData.audio.volume = v }
                            onIconClicked: a.modelData.audio.muted = !a.modelData.audio.muted
                        }
                    }
                }
            }
            Head { visible: page.apps.length === 0; text: "Apps show up here while they play something" }
            Head { text: "Play sound on" }
            Repeater {
                model: ScriptModel { values: page.outs }
                PickRow { required property var modelData; Layout.fillWidth: true; implicitHeight: 40; icon: page.pic(modelData); title: page.title(modelData); on: modelData === Pipewire.defaultAudioSink; onClicked: Pipewire.preferredDefaultAudioSink = modelData }
            }
            // the extras that change the sound
            Head { visible: Extras.on("equalizer"); text: "Equalizer" }
            Loader { active: Extras.on("equalizer"); visible: active; Layout.fillWidth: true; sourceComponent: eq }
            Head { visible: Extras.on("monobalance"); text: "Left and right" }
            Loader { active: Extras.on("monobalance"); visible: active; Layout.fillWidth: true; sourceComponent: sides }
            Head { text: "Microphone"; visible: page.ins.length > 0 }
            Repeater {
                model: ScriptModel { values: page.ins }
                PickRow { required property var modelData; Layout.fillWidth: true; implicitHeight: 40; icon: "mic"; title: page.title(modelData); on: modelData === Pipewire.defaultAudioSource; onClicked: Pipewire.preferredDefaultAudioSource = modelData }
            }
        }
    }
    Component {
        id: eq
        ColumnLayout {
            spacing: 8
            Flow {
                Layout.fillWidth: true; spacing: 6
                Repeater { model: Extras.get("equalizer").opts[0].options; PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: Shaper.preset === modelData.v; onClicked: Extras.set("equalizer", "preset", modelData.v) } }
                PillButton { implicitHeight: 28; icon: "speaker"; text: "More bass"; primary: Shaper.bass; onClicked: Extras.set("equalizer", "bass", !Shaper.bass) }
            }
            Row {
                id: bands
                Layout.fillWidth: true; Layout.preferredHeight: 132
                Repeater {
                    model: Rules.BANDS
                    Item {
                        id: band
                        required property int modelData
                        required property int index
                        readonly property real gain: Shaper.gains[index]
                        width: bands.width / Rules.BANDS.length; height: bands.height
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: (band.gain > 0 ? "+" : "") + band.gain; font.pixelSize: Theme.px(10); color: grab.pressed || grab.containsMouse ? Theme.text : Theme.subtext }
                        Rectangle {
                            id: rail
                            anchors.horizontalCenter: parent.horizontalCenter; y: 20; width: 6; height: 88; radius: Theme.r(3); color: Theme.alpha(Theme.text, 0.12)
                            readonly property real spot: height / 2 - band.gain / Rules.MOST * height / 2
                            Rectangle { width: parent.width; radius: parent.radius; color: Theme.accent; y: Math.min(rail.spot, rail.height / 2); height: Math.abs(rail.spot - rail.height / 2) }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 16; height: 16; radius: Theme.r(8); color: Theme.accent; border.width: 3; border.color: Theme.surface; y: rail.spot - 8 }
                        }
                        Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: Rules.hz(band.modelData); font.pixelSize: Theme.px(10); color: Theme.subtext }
                        MouseArea {
                            id: grab
                            anchors.fill: parent; hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
                            function go(y) { Shaper.setBand(band.index, (0.5 - (y - rail.y) / rail.height) * 2 * Rules.MOST) }
                            onPressed: e => go(e.y)
                            onPositionChanged: e => { if (pressed) go(e.y) }
                            onDoubleClicked: Shaper.setBand(band.index, 0)
                        }
                    }
                }
            }
            Label { visible: Shaper.note !== ""; text: Shaper.note; color: Theme.red; font.pixelSize: Theme.px(11) }
        }
    }
    Component {
        id: sides
        ColumnLayout {
            spacing: 8
            Slider {
                Layout.fillWidth: true
                icon: "headphones"; value: (Shaper.balance + 100) / 200
                text: Math.abs(Shaper.balance) < 1 ? "Middle" : Math.abs(Math.round(Shaper.balance)) + "% " + (Shaper.balance < 0 ? "left" : "right")
                onMoved: v => { const b = Math.round(v * 200 - 100); Extras.set("monobalance", "balance", Math.abs(b) < 6 ? 0 : b) }     // it catches in the middle
                onIconClicked: Extras.set("monobalance", "balance", 0)
            }
            RowLayout {
                Label { text: "The same sound on both sides, for one earbud"; font.pixelSize: Theme.px(12); Layout.fillWidth: true; Layout.leftMargin: 6 }
                Switch { on: Shaper.mono; onToggled: Extras.set("monobalance", "mono", !Shaper.mono) }
            }
        }
    }
}
