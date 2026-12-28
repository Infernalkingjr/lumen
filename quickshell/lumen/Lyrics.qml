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
