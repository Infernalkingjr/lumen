pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "SceneRules.js" as Rules

// A scene from the forum for a few minutes. What was there before is in a file from the start, so it comes back
// even if Lumen or the computer stopped in between. Then the scene, its picture and its theme go again, unless it's kept.
Singleton {
    id: root
    property var now: null               // { name, ends, wallpaper, theme, newTheme, before: { scene, places } }
    property bool loading: false
    property bool warned: false
    property string wrong: ""
    readonly property bool on: now !== null
    readonly property bool inIt: on && (Scenes.current === now.name || (Scenes.current === "" && Lumen.wallpaper === now.wallpaper && Lumen.themeId === now.theme))

    function start(id) {
        if (loading) return;
        if (on || Scenes.busy) { wrong = on ? "Go back from this one first" : "Still switching"; return }
        loading = true; wrong = "";
        Forum.send({ do: "scene", id: id }, a => {
            if (a.error) { loading = false; wrong = a.error; return }
            adder.themes = Lumen.themes.map(t => t.id); adder.command = [Lumen.bin, "scene", "add", a.path]; adder.running = true;       // checks it like any file from a stranger
        });
    }
    Process {
        id: adder
        property var themes: []
        stdout: StdioCollector { id: added }
        stderr: StdioCollector { id: addErr }
        onExited: code => {
            root.loading = false;
            const s = code === 0 ? Scenes.find(added.text.trim()) : null;
            if (!s) { root.wrong = addErr.text.trim().split("\n").pop().replace(/^lumen: /, "") || "That didn't work"; return }
            const was = Rules.scene(Scenes.snap("x")); was.others = "stay";
            root.warned = false;
            root.keepNow({ name: s.name, ends: Date.now() + 5 * 60000, wallpaper: s.wallpaper ?? Lumen.wallpaper, picture: s.wallpaper ?? "", theme: s.theme ?? Lumen.themeId, newTheme: !!s.theme && !themes.includes(s.theme), before: { scene: was, places: null, current: Scenes.current } });
            try { Scenes.use(s.name) } catch (e) { root.wrong = e.message; root.clean(); return }
            Forum.tell({ key: "trial", app: "Scenes", title: s.name, text: "For 5 minutes, then your own desktop comes back", icon: "timer", button: "Keep it", run: () => root.keep() });
        }
    }
    // where the windows were, once it has switched
    Connections { target: Scenes; function onPhaseChanged() { if (root.on && Scenes.phase === "reveal" && Scenes.current === root.now.name && Scenes.before && !root.now.before.places) root.keepNow(Object.assign({}, root.now, { before: Object.assign({}, root.now.before, { places: Scenes.before.places }) })) } }

    function keep() { if (on) keepNow(null) }
    function back() {
        if (!on || Scenes.busy) return;
        const b = now.before;
        if (!inIt) { clean(); return }   // switched to another one already: that stays
        Scenes.begin(b.scene, () => { Scenes.current = b.current ?? ""; Scenes.undoing = ""; Scenes.before = null; root.clean() }, b.places ?? undefined);
    }
    // only what the trial brought along
    function clean() {
        const n = now; keepNow(null);
        if (!n) return;
        if (Scenes.list.some(s => s.name === n.name)) Scenes.store(Scenes.list.filter(s => s.name !== n.name));
        tidy.rows = [n.picture.startsWith(Lumen.wallDir + "/") && !Scenes.list.some(s => s.wallpaper === n.picture) ? ["rm", "-f", "--", n.picture] : null, n.newTheme && !Scenes.list.some(s => s.theme === n.theme) ? [Lumen.bin, "theme", "rm", n.theme] : null].filter(c => c);
        tidy.restart();
    }
    // the picture is still on the screen while it changes
    Timer { id: tidy; property var rows: []; interval: 4000; onTriggered: { for (const r of rows) if (r[0] !== "rm" || Lumen.wallpaper !== r[3]) if (r[0] === "rm" || Lumen.themeId !== r[3]) Quickshell.execDetached(r); rows = [] } }

    Timer {
        id: beat; running: root.on; interval: 3000; repeat: true
        onTriggered: root.tick()
    }
    function tick() {
        if (!on || !Scenes.loaded || !Desktop.loaded || !Prefs.loaded) return;
        const left = now.ends - Date.now();
        if (left <= 0) { back(); beat.interval = 2000; return }
        if (left <= 30000 && !warned) { warned = true; if (inIt) Forum.tell({ key: "trial", app: "Scenes", title: "Back to your own desktop in " + Math.round(left / 1000) + " seconds", icon: "timer", button: "Keep it", run: () => root.keep() }) }
        beat.interval = Math.max(500, Math.min(20000, left > 30000 ? left - 30000 : left));       // worked out again each time, so it isn't late
    }
    Connections { target: Scenes; function onCurrentChanged() { if (root.on && Scenes.current && Scenes.current !== root.now.name && root.now.before.places) root.clean() } }

    function keepNow(v) { now = v; if (v) { file.setText(JSON.stringify(v)); beat.interval = 3000 } else file.setText("{}") }
    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/scene-trial.json"
        printErrors: false; blockLoading: true; atomicWrites: true
        onLoaded: {
            if (root.now) return;
            try { const j = JSON.parse(text()); if (j.name && j.before?.scene && Number.isFinite(j.ends)) { j.before.scene = Rules.scene(j.before.scene); j.picture = String(j.picture ?? ""); j.ends = Math.min(j.ends, Date.now() + 5 * 60000); root.now = j } } catch (e) {}
        }
    }
}
