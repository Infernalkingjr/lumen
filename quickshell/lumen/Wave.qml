import QtQuick
import Quickshell.Services.Pipewire

// Bars that follow what is really playing: the loudness of the last moments, newest in the middle.
// It moves in steps, because redrawing the island 60 times a second is a lot of work for a few bars.
Row {
    id: w
    property bool on: false
    property int bars: 5
    property real tall: 16
    property real thick: 3
    property color color: Theme.accent
    spacing: 2
    property var past: []
    Connections { target: LowPower; function onOnChanged() { w.past = [] } }
    property real loud: 0.2           // the loudest lately, so quiet songs move too
    PwNodePeakMonitor { id: ear; node: Pipewire.defaultAudioSink; enabled: w.on && !LowPower.on }
    Timer {
        interval: 90; repeat: true; running: w.on && !LowPower.on
        onTriggered: {
            const p = ear.peak || 0;
            w.loud = Math.max(0.05, p, w.loud * 0.985);
            w.past = [p / w.loud, ...w.past].slice(0, Math.ceil(w.bars / 2));
        }
    }
    Repeater {
        model: w.bars
        Rectangle {
            required property int index
            readonly property int from: Math.abs(index - Math.floor(w.bars / 2))
            width: w.thick; radius: Prefs.corners === "square" ? 0 : width / 2
            anchors.verticalCenter: parent?.verticalCenter
            color: w.color
            height: Math.max(w.thick, w.tall * Math.pow(w.past[from] ?? 0, 1.4) * (1 - from / w.bars * 0.5))
        }
    }
}
