import QtQuick
import Quickshell
import ".."

Scope {
    id: s
    readonly property string scene: Scenes.current
    readonly property var map: {
        const m = {};
        for (const part of Extras.opt("scenestatus", "map").split(/[,\n]/)) { const i = part.lastIndexOf(":"); if (i > 0 && part.slice(i + 1).trim()) m[part.slice(0, i).trim().toLowerCase()] = part.slice(i + 1).trim().slice(0, 40) }
        return m;
    }
    onSceneChanged: go()
    function go() {
        if (!scene) return;
        const now = map[scene.toLowerCase()] ?? "";
        if (now) Forum.lendStatus("scene", now); else Forum.returnStatus("scene");
    }
    // Lumen closing isn't turning it off
    Component.onDestruction: if (!Extras.on("scenestatus")) Forum.returnStatus("scene")
}
