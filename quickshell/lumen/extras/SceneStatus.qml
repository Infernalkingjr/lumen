import QtQuick
import Quickshell
import ".."

Scope {
    id: s
    property string put: ""              // what this put there, so it only takes back its own
    readonly property string scene: Scenes.current
    readonly property var map: {
        const m = {};
        for (const part of Extras.opt("scenestatus", "map").split(/[,\n]/)) { const i = part.lastIndexOf(":"); if (i > 0 && part.slice(i + 1).trim()) m[part.slice(0, i).trim().toLowerCase()] = part.slice(i + 1).trim().slice(0, 40) }
        return m;
    }
    onSceneChanged: go()
    function go() {
        if (!Forum.knows("status") || !scene) return;
        const now = map[scene.toLowerCase()] ?? "", there = Forum.mine.status ?? "";
        if (now) { if (now !== there) Forum.setMine({ status: now }); put = now; return }
        if (put && put === there) Forum.setMine({ status: "" });
        put = "";
    }
    Component.onDestruction: if (!Extras.on("scenestatus") && put && put === Forum.mine.status) Forum.setMine({ status: "" })
}
