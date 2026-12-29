pragma Singleton
import QtQuick
import Quickshell

// The words of the song that's playing, from lrclib.net. Only asked for when the words are opened:
// that sends them the song's name and who it's by, nothing else.
Singleton {
    id: root
    property bool shown: false
    property string song: ""
    property var lines: []           // [{ at (seconds), text }]; at is -1 when the words have no times
    property string note: ""
    property var kept: ({})
    readonly property bool timed: lines.length > 0 && lines[0].at >= 0
    // the extras that show the words by themselves: over the windows, full screen, on the lock screen
    property bool karaoke: false
    readonly property bool follow: Play.has && (karaoke || Extras.on("floatlyrics") && Play.playing || Extras.on("lockscreen") && Extras.opt("lockscreen", "words") && Sys.locked && Play.playing)
    property real pos: 0
    readonly property int now: follow && timed ? at(pos) : -1
    readonly property string line: now >= 0 ? lines[now].text : ""
    readonly property string playing: Play.title + "\n" + Play.artist
    onFollowChanged: if (follow) asking.restart()
    onPlayingChanged: if (follow) asking.restart()
    Timer { id: asking; interval: 400; onTriggered: if (root.follow) root.ask(Play.title, Play.artist, Play.timed ? Play.player.length : 0) }     // the artist comes a moment after the title
    Timer { interval: 200; repeat: true; triggeredOnStart: true; running: root.follow && root.timed; onTriggered: root.pos = Play.player?.position ?? 0 }
    function jump(i) { if (timed && lines[i] && Play.player?.canSeek) { Play.player.position = lines[i].at; pos = lines[i].at } }
    function parse(lrc) {
        const out = [];
        for (const l of String(lrc).split("\n")) {
            const text = l.replace(/\[[^\]]*\]/g, "").trim();
            const stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g; let m;
            while ((m = stamp.exec(l)) !== null) out.push({ at: Number(m[1]) * 60 + Number(m[2]), text: text });
        }
        return out.sort((a, b) => a.at - b.at);
    }
    function at(pos) { let i = -1; for (let k = 0; k < lines.length && lines[k].at <= pos + 0.2; k++) i = k; return i }
    function ask(title, artist, length) {
        const key = title + "\n" + artist;
        if (!title || key === song) return;
        song = key; lines = []; note = "Looking for the words";
        if (kept[key]) { lines = kept[key]; note = ""; return }
        const x = new XMLHttpRequest(), q = "track_name=" + encodeURIComponent(title) + "&artist_name=" + encodeURIComponent(artist);
        x.timeout = 12000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || root.song !== key) return;
            let l = [];
            try {
                const all = JSON.parse(x.responseText).filter(r => !r.instrumental && (r.syncedLyrics || r.plainLyrics));
                const near = r => Math.abs((r.duration || 0) - length);
                all.sort((a, b) => (!!b.syncedLyrics - !!a.syncedLyrics) || near(a) - near(b));
                const best = all[0];
                if (best) l = best.syncedLyrics ? parse(best.syncedLyrics) : best.plainLyrics.split("\n").map(t => ({ at: -1, text: t.trim() }));
            } catch (e) { console.warn("lumen: no lyrics:", x.status, e); root.note = "Couldn't get the words"; root.song = ""; return }
            root.kept[key] = l; root.lines = l; root.note = l.length ? "" : "No words found for this song";
        };
        x.open("GET", "https://lrclib.net/api/search?" + q); x.send();
    }
}
