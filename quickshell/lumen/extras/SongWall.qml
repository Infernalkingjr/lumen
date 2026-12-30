import QtQuick
import Quickshell
import ".."

// Of your own wallpapers, the one with the colours of the cover. The one you had comes back when the music stops, or when this is switched off
Scope {
    id: s
    property string mine: ""         // the one they had
    property string ours: ""         // the one put on for the song
    Component.onCompleted: { Lumen.makeThumbs(); Walls.count; Walls.findHues() }
    Connections { target: Lumen; function onThumbsVersionChanged() { Walls.findHues() } function onWallpaperChanged() { if (Lumen.wallpaper !== s.ours && s.mine) { s.mine = ""; s.ours = ""; s.note() } } }      // they picked another one: that's theirs now
    // where the cover is in the rainbow, like Walls.hues: 0 to 1, or from 1 for grey ones
    function hue(l) {
        let best = 0, h = 0, light = 0, all = 0;
        for (const [n, hex] of l) { const c = Qt.color(hex), much = n * c.hslSaturation * (1 - Math.abs(2 * c.hslLightness - 1)); light += n * c.hslLightness; all += n; if (much > best) { best = much; h = c.hslHue } }
        return best > all * 0.04 ? h : 2 - light / Math.max(1, all);
    }
    function pick() {
        if (!Covers.on || !Covers.colours.length) return;
        const want = hue(Covers.colours), far = h => h === undefined ? 9 : (h > 1) !== (want > 1) ? 3 : want > 1 ? Math.abs(h - want) : Math.min(Math.abs(h - want), 1 - Math.abs(h - want));
        const l = Walls.list().map(w => ({ w: w, d: far(Walls.hues[w.fileName]) })).filter(x => x.d < 0.12).sort((a, b) => a.d - b.d).slice(0, 3);
        if (!l.length || l.some(x => x.w.filePath === Lumen.wallpaper)) return;      // none like it, or it's there already
        if (!mine) mine = Lumen.wallpaper;
        ours = l[Math.floor(Math.random() * l.length)].w.filePath; note(); Lumen.setWallpaper(ours);
    }
    function back() { if (mine && Lumen.wallpaper === ours) { const m = mine; mine = ""; ours = ""; note(); Lumen.setWallpaper(m) } }
    function note() { kept.keep({ mine: mine, ours: ours }) }
    Connections { target: Covers; function onColoursChanged() { s.pick() } function onOnChanged() { if (Covers.on) s.pick(); else s.back() } }
    Connections { target: Walls; function onHuesChanged() { s.pick() } }
    Component.onDestruction: if (Extras.loaded && !Extras.on("songwall")) back()
    Kept { id: kept; name: "songwall"; onRead: t => { const j = JSON.parse(t); if (typeof j?.mine === "string" && j.mine.startsWith("/") && j.ours === Lumen.wallpaper) { s.mine = j.mine; s.ours = j.ours; if (!Covers.playing) late.restart() } } }
    Timer { id: late; interval: 9000; onTriggered: if (!Covers.on) s.back() }
}
