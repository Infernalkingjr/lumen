pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What hum plays next, and the heart of its song, for the extras "upnext" and "heart". hum tells it when it's asked, so it's only asked
// while somebody looks, when the song changes, and after something was changed. An older hum doesn't know the question
Singleton {
    id: root
    readonly property var hum: Play.hum
    readonly property bool on: hum !== null && (Extras.on("upnext") || Extras.on("heart"))
    property int looks: 0            // how many lists are on the screen
    property var now: null
    property var next: []
    property int more: 0
    property bool can: false         // the song can be liked
    property bool old: false         // hum doesn't know what it's asked
    readonly property bool liked: now?.liked === true
    readonly property string song: (hum?.trackTitle ?? "") + "\n" + (hum?.trackArtist ?? "")
    function call(p, args) { p.command = ["timeout", "3", "busctl", "--user", "--json=short", "call", "org.mpris.MediaPlayer2.hum", "/org/mpris/MediaPlayer2", "local.hum.Songs", ...args]; p.running = true }
    function answer(text) { try { return JSON.parse(text).data[0] } catch (e) { return null } }
    function ask() { if (!on) return; if (asking.running) asking.again = true; else call(asking, ["Queue"]) }
    function clear() { now = null; next = []; more = 0; can = false; old = false }
    onOnChanged: if (on) soon.restart(); else clear()
    onSongChanged: if (on) { now = null; next = []; soon.restart() }
    onLooksChanged: if (looks) ask()
    Component.onCompleted: if (on) soon.restart()
    Timer { id: soon; interval: 250; onTriggered: root.ask() }         // the artist comes a moment after the title
    Timer { interval: 2500; repeat: true; running: root.on && root.looks > 0 && !root.old; onTriggered: root.ask() }
    Process {
        id: asking
        property bool again: false
        stdout: StdioCollector { id: told }
        onExited: code => {
            if (!root.on) return;
            root.old = code === 1;       // not for a hum that was only slow
            try {
                const d = JSON.parse(root.answer(told.text)), song = s => ({ at: Number(s.at), id: String(s.id), title: String(s.title), artist: String(s.artist), seconds: Number(s.seconds) || 0, liked: s.liked === true });
                root.now = d.now ? song(d.now) : null; root.can = d.can === true; root.more = Number(d.more) || 0;
                const n = d.next.map(song); if (JSON.stringify(n) !== JSON.stringify(root.next)) root.next = n;
            } catch (e) { root.now = null; root.next = []; root.more = 0; root.can = false }
            if (again) { again = false; root.ask() }
        }
    }
    // the song has to be the one that was shown: hum says no to another
    function play(s) { if (!doing.running) call(doing, ["Play", "is", "--", String(s.at), s.id]) }
    function remove(s) { if (doing.running) return; next = next.filter(n => !(n.at === s.at && n.id === s.id)); call(doing, ["Remove", "is", "--", String(s.at), s.id]) }
    Process { id: doing; onExited: soon.restart() }
    signal hearted(var how)          // { done, liked, title, artist, calm } or null when hum doesn't know it
    function heart() { if (!liking.running) call(liking, ["Like", "s", ""]) }
    Process { id: liking; stdout: StdioCollector { id: said } onExited: { let how = null; try { how = JSON.parse(root.answer(said.text)) } catch (e) {} root.hearted(how); soon.restart() } }
}
