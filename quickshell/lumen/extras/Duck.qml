import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import ".."
import "SoundWay.js" as Way

// Music fades down while another app makes sound, and comes back after it. It listens to how loud things are, never to what's said
Scope {
    id: root
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isSink && n.isStream && !(n.name ?? "").startsWith("lumen-sound"))
    PwObjectTracker { objects: root.streams }
    readonly property string app: Extras.opt("duck", "app")
    readonly property var names: app ? [app] : Play.has ? [Play.player.identity, Play.player.desktopEntry] : []
    readonly property var music: streams.filter(n => Way.same(n.properties, names))
    readonly property var others: music.length && (Play.playing || app) ? streams.filter(n => !music.includes(n) && !n.audio.muted) : []
    property real heard: 0           // when something else was last loud
    property real since: 0
    property bool low: false
    property var was: ({})           // node id → { v: how loud it was, now: what it was last put to }
    // what it was, in case Lumen ends while it's quiet
    Kept { id: file; name: "music-before"; onRead: t => { const j = JSON.parse(t); if (typeof j?.name === "string" && typeof j.v === "number" && j.v > 0 && j.v <= 1.5) root.left = j } }
    property var left: null
    onMusicChanged: if (left && music.length) mend.restart()
    Timer { id: mend; interval: 800; onTriggered: { for (const n of root.music) if (root.left && Way.name(n.properties) === root.left.name && !root.low && Math.abs(n.audio.volume - root.left.to) < 0.03) n.audio.volume = root.left.v; root.left = null; file.keep(({})) } }
    // a peak that stands still is an app that's paused
    Instantiator { id: ears; model: ScriptModel { values: root.others } PwNodePeakMonitor { required property var modelData; property bool moved: false; node: modelData; enabled: Way.hears(modelData); onPeakChanged: moved = true } }
    Timer { interval: 120; repeat: true; running: root.others.length > 0; onTriggered: { let any = false; for (let i = 0; i < ears.count; i++) { const e = ears.objectAt(i); if (!e) continue; any = any || e.moved && e.peak > Way.FAINT; e.moved = false } if (any) root.loud() } }
    function loud() { const t = Date.now(); if (t - heard > 700) since = t; heard = t; if (!low && t - since > 350) down(); quiet.restart() }
    Timer { id: quiet; interval: 2500; onTriggered: root.low = false }
    onOthersChanged: if (!others.length && low) quiet.restart()
    function down() {
        const o = Object.assign({}, was); for (const n of music) if (!o[n.id]) o[n.id] = { v: n.audio.volume, now: n.audio.volume }; was = o; low = true;
        const n = music[0]; if (n) file.keep({ name: Way.name(n.properties), v: o[n.id].v, to: Math.min(o[n.id].v, o[n.id].v * Extras.opt("duck", "to") / 100) });
    }
    // half a second down, a little longer back up
    Timer {
        interval: 40; repeat: true; running: Object.keys(root.was).length > 0
        onTriggered: {
            const o = {};
            for (const n of root.streams) {
                const w = root.was[n.id]; if (!w) continue;
                if (Math.abs(n.audio.volume - w.now) > 0.03) continue;       // somebody moved it: it's theirs
                const to = root.low ? w.v * Extras.opt("duck", "to") / 100 : w.v, step = w.v * (root.low ? 0.08 : 0.04), v = Math.abs(to - w.now) <= step ? to : w.now + Math.sign(to - w.now) * step;
                if (v !== w.now) n.audio.volume = v;
                if (root.low || v !== w.v) o[n.id] = { v: w.v, now: v };
            }
            if (!root.low && !Object.keys(o).length) file.keep(({}));
            root.was = o;
        }
    }
    Component.onDestruction: { for (const n of streams) if (was[n.id] && Math.abs(n.audio.volume - was[n.id].now) <= 0.03) n.audio.volume = was[n.id].v; file.keep(({})) }
}
