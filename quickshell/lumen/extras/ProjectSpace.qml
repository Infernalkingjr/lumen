import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// A project picked in the launcher gets a workspace with its name: a terminal in its folder, and your editor. Picked again, it goes there.
Scope {
    id: root
    property var opened: ({})        // path → workspace number, as long as there's something on it
    Connections { target: Extras; function onAct(id, path) { if (id === "projectspace" && path.startsWith("/")) root.go(path) } }
    function go(path) {
        const all = Hyprland.workspaces.values, name = path.split("/").pop().replace(/[^\w .-]/g, "").slice(0, 24) || "Project", there = all.find(w => w.id > 0 && (w.id === opened[path] || w.name === name) && Hyprland.toplevels.values.some(t => t.workspace === w));
        if (there) { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${there.id} })`); return }
        // the one you're on when it's empty, or the first free one
        const used = Hyprland.toplevels.values.map(t => t.workspace?.id), here = Hyprland.focusedWorkspace?.id ?? 0; let n = 1;
        if (here > 0 && !used.includes(here)) n = here; else while (used.includes(n) || all.some(w => w.id === n && w.active)) n++;
        opened = Object.assign({}, opened, { [path]: n });
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${n} })`);
        Hyprland.dispatch(`hl.dsp.workspace.rename({ workspace = ${n}, name = "${name}" })`);
        start.path = path; start.restart();
    }
    // when the workspace is there
    Timer {
        id: start
        property string path
        interval: 180
        onTriggered: {
            const id = Extras.opt("projectspace", "editor"), e = id ? DesktopEntries.applications.values.find(e => e.id === id) : null;
            if (Extras.opt("projectspace", "term") || !e) Quickshell.execDetached(["foot", "-D", path]);
            if (e) { const c = e.command.filter(a => !/^%[a-zA-Z]$/.test(a)).concat([path]); Quickshell.execDetached({ command: e.runInTerminal ? ["foot", "-D", path, "-e"].concat(c) : c, workingDirectory: path }) }
        }
    }
}
