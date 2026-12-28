import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

// Where sound comes out, which microphone, and how loud each app is.
ColumnLayout {
    id: page
    signal back()
    property bool alone: false       // a page in the Settings window
    spacing: 8
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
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
        implicitHeight: Math.min(in_.implicitHeight, 440); contentHeight: in_.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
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
            Head { text: "Microphone"; visible: page.ins.length > 0 }
            Repeater {
                model: ScriptModel { values: page.ins }
                PickRow { required property var modelData; Layout.fillWidth: true; implicitHeight: 40; icon: "mic"; title: page.title(modelData); on: modelData === Pipewire.defaultAudioSource; onClicked: Pipewire.preferredDefaultAudioSource = modelData }
            }
        }
    }
}
