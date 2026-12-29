pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// What's playing, and its words. lrclib.net is only asked while "Song words" is on: it gets the song's name and who it's by.
Singleton {
    id: root
    readonly property var hum: Mpris.players.values.find(p => p.desktopEntry === "local.hum.Player" && (p.trackTitle ?? "") !== "") ?? null
    readonly property var player: hum ?? Mpris.players.values.find(p => p.isPlaying) ?? held
    property var held: null                  // paused on the lock screen: it stays, or nobody could go on with it
    readonly property bool playing: player?.isPlaying ?? false
    onPlayingChanged: if (playing) held = player
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property bool shown: title !== "" && Look.has("buttons")
    readonly property string art: Look.has("cover") && title !== "" && /^(file|https):\/\//.test(player?.trackArtUrl ?? "") ? player.trackArtUrl : ""
    readonly property real length: player?.lengthSupported ? player.length : 0
    property real pos: 0
    readonly property real part: length > 0 ? Math.max(0, Math.min(1, pos / length)) : 0
    Timer { interval: root.lines.length ? 150 : 1000; repeat: true; triggeredOnStart: true; running: root.playing; onTriggered: root.pos = root.player?.position ?? 0 }

    property var lines: []                   // [{ at (seconds), text }]
    readonly property int now: { let i = -1; for (let k = 0; k < lines.length && lines[k].at <= pos + 0.25; k++) i = k; return i }
    readonly property bool words: Look.has("words") && lines.length > 0 && playing
    readonly property string key: title + "\n" + artist
    property string asked: ""
    onKeyChanged: { lines = []; ask.restart() }
    Timer { id: ask; interval: 500; onTriggered: root.find() }        // the artist comes a moment after the title
    function parse(lrc) {
        const out = [];
        for (const l of String(lrc).slice(0, 60000).split("\n")) {
            const text = l.replace(/\[[^\]]*\]/g, "").trim().slice(0, 200), stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g; let m;
            while ((m = stamp.exec(l)) !== null) out.push({ at: Number(m[1]) * 60 + Number(m[2]), text: text || "♪" });
        }
        return out.sort((a, b) => a.at - b.at);
    }
    function find() {
        if (!title || !Look.has("words") || asked === key) return;
        const mine = asked = key, length_ = length, x = new XMLHttpRequest(); x.timeout = 12000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || root.asked !== mine) return;
            try {
                const all = JSON.parse(x.responseText).filter(r => r.syncedLyrics), near = r => Math.abs((r.duration || 0) - length_);
                all.sort((a, b) => near(a) - near(b)); root.lines = all.length ? root.parse(all[0].syncedLyrics) : [];
            } catch (e) { root.asked = "" }
        };
        x.open("GET", "https://lrclib.net/api/search?track_name=" + encodeURIComponent(title) + "&artist_name=" + encodeURIComponent(artist)); x.send();
    }
}
