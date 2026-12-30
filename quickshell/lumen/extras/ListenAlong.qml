import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import ".."

// Friends hear the same song at the same second. Only its name and where it is go over the forum: each computer plays its own copy
Scope {
    id: root
    // not from a browser: what's watched there is nobody's business
    function music(p) { return p && (p.trackTitle ?? "") !== "" && !/firefox|chrom|brave|vivaldi|opera|edge|zen|librewolf|browser|plasma/i.test((p.desktopEntry ?? "") + " " + (p.identity ?? "")) }
    readonly property var player: Play.hum ?? Mpris.players.values.find(p => music(p) && p.isPlaying) ?? Mpris.players.values.find(p => music(p)) ?? null
    readonly property bool can: Forum.knows("now")
    readonly property bool share: can && Extras.opt("alongside", "share") && !who
    readonly property bool plays: player?.isPlaying ?? false
    readonly property string song: share && player ? [player.trackTitle, player.trackArtist, plays].join("\n") : ""
    property bool said: false
    function say() {
        if (!can || !song && !said) return;
        said = song !== "";
        Forum.send(song ? { do: "now", title: player.trackTitle.slice(0, 120), artist: (player.trackArtist ?? "").slice(0, 120), pos: Math.max(0, player.position).toFixed(1), playing: plays ? 1 : 0 } : { do: "now", title: "" }, a => { if (a.error) console.warn("lumen: forum:", a.error) });
    }
    onSongChanged: soon.restart()
    Timer { id: soon; interval: 1200; onTriggered: root.say() }
    Timer { interval: 20000; repeat: true; running: root.song !== "" && root.plays; onTriggered: root.say() }       // somebody may have moved in the song
    Component.onDestruction: { if (said) Forum.send({ do: "now", title: "" }, () => {}); Extras.dot("alongside", null) }

    // ---------- listening ----------
    property int who: 0
    property real ahead: 0               // the forum's clock minus this one
    property string state: ""
    readonly property var friend: who ? Forum.friends.find(f => f.id === who) ?? null : null
    readonly property string theirs: friend?.song ? JSON.stringify(friend.song) : ""
    onTheirsChanged: if (who) { if (theirs) { gone.stop(); pass() } else gone.restart() }
    Timer { id: gone; interval: 15000; onTriggered: { root.stop(); Action.show("headset_off", "The music is over") } }
    function pass() { if (tool.running && theirs) { const s = JSON.parse(theirs); tool.write(JSON.stringify({ title: s.title, artist: s.artist, start: s.start - ahead, pos: s.pos, playing: s.playing }) + "\n") } }
    function listen(id) {
        const f = Forum.friends.find(f => f.id === id), t = Date.now();
        if (!f?.song) return Action.show("headset_off", "There's no song right now");
        Forum.send({ do: "now" }, a => {
            if (a.error) return Action.show("headset_off", a.error);
            root.ahead = a.now - (t + Date.now()) / 2000;
            if (root.player?.isPlaying && root.player.canPause) root.player.pause();
            root.who = id; Extras.dot("alongside", { icon: "headphones", what: "stop" });
            if (tool.running) root.pass(); else { tool.stdinEnabled = true; tool.running = true }
        });
    }
    function stop() { who = 0; gone.stop(); state = ""; Extras.dot("alongside", null); tool.stdinEnabled = false }
    property bool quiet: false           // yours was off since you began to listen
    onPlaysChanged: if (!plays) quiet = true; else if (who && quiet) stop()          // you put something on yourself
    onWhoChanged: quiet = !plays
    Process {
        id: tool
        command: [Forum.tool, "along"]
        stdinEnabled: true
        onStarted: root.pass()
        stdout: SplitParser { onRead: l => { let j; try { j = JSON.parse(l) } catch (e) { return } if (!root.who) return; root.state = j.state; if (j.state === "none") Action.show("music_off", "Couldn't find that song"); else if (j.state === "playing" && root.friend) Action.show("headphones", "With " + root.friend.name) } }
        onExited: if (root.who) root.stop()
    }
    Connections { target: Extras; function onAct(id, what) { if (id !== "alongside") return; if (what === "stop") root.stop(); else if (what === "with") Extras.open("alongside"); else if (what.startsWith("to:")) root.listen(Number(what.slice(3))) } }
    LazyLoader {
        active: Extras.windows.includes("alongside")
        FriendPicker {
            extra: "alongside"; title: "Listen along"; knows: "now"; button: "Listen"; list: Forum.friends.filter(f => f.song); nobody: "None of your friends has a song on right now"
            line: f => f.song ? [f.song.title, f.song.artist].filter(x => x).join(", ") : ""
            onPicked: f => { root.listen(f.id); Extras.shut("alongside") }
        }
    }
}
