import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."
import "Round3Rules.js" as Rules

// The game that's open here goes to friends on the forum, and theirs come here
Scope {
    id: root
    readonly property bool can: Forum.knows("now")
    readonly property var open: Hyprland.toplevels.values.find(t => Rules.isGame(Hidden.app(t), Hidden.entry(t)?.categories)) ?? null
    readonly property string game: !open ? "" : (/^steam_app_|\.exe$/i.test(Hidden.app(open)) ? open.title : Hidden.name(open)).slice(0, 60)
    readonly property string join: Extras.opt("playing", "join").trim()
    readonly property string now: can ? game + "\n" + (game ? join : "") : ""
    property bool said: false            // the forum has a game of ours
    function say() { if (!can || (!game && !said)) return; said = game !== ""; Forum.send({ do: "now", game: game, join: game ? join : "" }, a => { if (a.error) console.warn("lumen: forum:", a.error) }) }
    onNowChanged: soon.restart()
    Timer { id: soon; interval: 1500; onTriggered: root.say() }
    Timer { interval: 100000; repeat: true; running: root.can && root.game !== ""; onTriggered: root.say() }
    Component.onDestruction: if (said) Forum.send({ do: "now", game: "" }, () => {})

    property var was: null
    property var told: ({})
    readonly property var friends: Forum.friends
    onFriendsChanged: look()
    Component.onCompleted: look()
    function look() {
        if (!Forum.on) { was = null; return }
        const l = {}; for (const f of friends) if (f.game) l[f.id] = f.game;
        const old = was; was = l;
        if (!old) return;
        for (const f of friends) {
            if (!f.game || old[f.id] === f.game || Date.now() - (told[f.id + f.game] ?? 0) < 20 * 60000) continue;
            told[f.id + f.game] = Date.now();
            Forum.tell({ key: "game" + f.id, title: f.name + " is playing " + f.game, icon: "sports_esports", image: Forum.faces[f.name] ?? "", button: f.join ? (Extras.opt("playing", "prism").trim() ? "Join" : "Copy the address") : "", run: f.join ? () => root.enter(f.id) : null });
        }
    }
    function enter(id) {
        const to = Forum.friends.find(f => f.id === id)?.join ?? "", inst = Extras.opt("playing", "prism").trim();
        if (!/^[A-Za-z0-9]([A-Za-z0-9.-]{0,60}[A-Za-z0-9])?(:\d{1,5})?$/.test(to)) return Action.show("sports_esports", "They aren't playing any more");
        if (inst && !inst.startsWith("-")) { Quickshell.execDetached(["prismlauncher", "--launch", inst, "--server", to]); Action.show("sports_esports", "Joining " + to) }
        else { Quickshell.execDetached(["wl-copy", "--", to]); Action.show("content_copy", to) }
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "playing" && what.startsWith("join:")) root.enter(Number(what.slice(5))) } }
}
