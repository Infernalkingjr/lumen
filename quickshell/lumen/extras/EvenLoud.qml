import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import ".."
import "SoundWay.js" as Way

// Every app about as loud: each one's own slider goes down until its loud parts are where you want them. Never over 100%
Scope {
    id: root
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isSink && n.isStream && !(n.name ?? "").startsWith("lumen-sound"))
    PwObjectTracker { objects: root.streams }
    readonly property real want: Extras.opt("evenloud", "level")
    Instantiator {
        model: ScriptModel { values: root.streams }
        Scope {
            id: one
            required property var modelData
            readonly property var audio: modelData.audio
            property real before: -1         // the slider when it came
            property real put: -1            // what it was last put to
            property bool theirs: false      // somebody moved it, so it stays there
            property var tops: []            // the loudest moment of each half second that had sound in it
            property real top: 0             // a peak that stands still is a paused app, not a sound
            property bool skip: false
            PwNodePeakMonitor { id: ear; node: one.modelData; enabled: !one.theirs && Way.hears(one.modelData); onPeakChanged: if (peak > one.top) one.top = peak }
            Timer {
                interval: 500; repeat: true; running: !one.theirs && !!one.audio
                onTriggered: {
                    const v = one.audio.volume, t = one.top; one.top = 0;
                    if (one.before < 0) { one.before = v; one.put = v; return }
                    if (Math.abs(v - one.put) > 0.02) { one.theirs = true; return }
                    if (t < Way.FAINT || one.audio.muted) return;
                    if (one.skip) { one.skip = false; return }          // it's off for a moment after a change
                    one.tops = [...one.tops, Math.min(1, t)].slice(-12); if (one.tops.length < 3) return;
                    const s = [...one.tops].sort((a, b) => a - b), to = Way.slider(s[Math.floor(s.length * 0.75)], root.want), d = to - v;
                    if (Math.abs(d) > 0.03) { one.put = v + Math.max(-0.12, Math.min(0.06, d)); one.audio.volume = one.put; one.skip = true }
                }
            }
            Component.onDestruction: if (one.before >= 0 && !one.theirs && one.audio && Math.abs(one.audio.volume - one.put) <= 0.02) one.audio.volume = one.before
        }
    }
}
