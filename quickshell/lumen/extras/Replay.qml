import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The last seconds, kept in memory by gpu-screen-recorder (-r) and only written when asked. Not in low power, and not
// while the screen is locked: it starts fresh after that, so a lock screen is never in one.
Scope {
    id: root
    readonly property int long: Extras.opt("replay", "long")
    readonly property string how: [long, Extras.opt("replay", "sound"), Extras.opt("replay", "fps")].join(" ")
    readonly property bool want: LowPower.ready && !LowPower.on && !Sys.locked && fails < 3
    property int fails: 0
    property real began: 0
    property bool again: false
    onWantChanged: check()
    onHowChanged: { fails = 0; if (rec.running) { again = true; rec.signal(2) } else check() }
    Component.onCompleted: check()
    Component.onDestruction: Extras.dot("replay", null)
    function check() {
        if (!want && rec.running) rec.signal(2);
        else if (want && !rec.running) { rec.command = [Sys.helper, "replay", String(long), Extras.opt("replay", "sound"), String(Extras.opt("replay", "fps")), Lumen.focusedScreen()?.name ?? ""]; began = Date.now(); rec.running = true }
    }
    Process {
        id: rec
        onRunningChanged: Extras.dot("replay", running ? { icon: "replay", tone: "red", what: "save" } : null)
        onExited: {
            if (!root.want || root.again) { root.again = false; Qt.callLater(root.check); return }
            root.fails = Date.now() - root.began > 60000 ? 1 : root.fails + 1;       // one that ran fine for long gets its tries back
            if (root.fails < 3) retry.restart();
            else Apps.show("replay", { title: "The last seconds aren't kept", text: "The recorder doesn't start here. Turn the extra off and on to try again", icon: "replay", tone: "yellow", seconds: 60, actions: [{ id: "ok", label: "OK" }] }, () => Apps.hide("replay"));
        }
    }
    Timer { id: retry; interval: 4000; onTriggered: root.check() }

    Connections { target: Extras; function onAct(id, what) { if (id === "replay" && what === "save") root.save() } }
    property int kept: 0
    function words(s) { return s < 60 ? s + " seconds" : s === 60 ? "minute" : s % 60 ? Math.floor(s / 60) + " min " + s % 60 + " s" : s / 60 + " minutes" }
    function save() {
        const been = Math.floor((Date.now() - began) / 1000);
        if (!rec.running) { Action.show("replay", LowPower.on ? "Off in low power" : "It isn't recording"); return }
        if (been < 3) { Action.show("replay", "It only just started"); return }
        if (finder.running) return;
        kept = Math.min(been, long); finder.command = [Sys.helper, "new-video", "Replays", String(Math.floor(Date.now() / 1000))]; finder.running = true;
        rec.signal(10); Action.show("replay", "Saving");
    }
    Process {
        id: finder
        stdout: StdioCollector { id: found }
        onExited: {
            const f = found.text.trim(); if (!f.startsWith("/")) { Action.show("replay", "It didn't get saved"); return }
            Action.show("replay", "Saved the last " + root.words(root.kept));
            Apps.show("replay", { title: "The last " + root.words(root.kept), text: "In Videos/Replays", icon: "replay", tone: "red", seconds: 25, open: true, actions: [...(Extras.on("clipedit") ? [{ id: "cut", label: "Cut" }] : []), { id: "folder", label: "Folder" }] },
                      a => { Apps.hide("replay"); if (a === "cut") Jobs.editing = f; else if (a === "folder") Jobs.folder(f); else Qt.openUrlExternally(Shelf.url(f)) });
        }
    }
}
