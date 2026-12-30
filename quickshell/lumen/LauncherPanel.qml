import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Io
import "Remind.js" as Remind
import "LauncherRules.js" as Rules
import "ActionRules.js" as Actions
import "FocusRules.js" as FocusRules

// App launcher inside the island.
//   type to search apps, open windows, Relay's workflows and project folders · "=2*21" calculator · "/" lists commands · Enter launches
//   ";" what you copied (Shift+Delete forgets one) · ":" emoji
// Lumen.openMenu shows a short list instead: capture, record, share, reminder, task, project or focus.
Item {
    id: root
    implicitWidth: 560
    implicitHeight: 74 + Math.min(list.count, 7) * 52 + (list.count > 0 ? 8 : 0) + results.filter(r => r.data.wrap).length * 22 + (hint.visible ? 40 : 0)

    property string query: ""
    readonly property string menu: Lumen.launcherMenu
    readonly property bool calc: !menu && query.startsWith("=")
    readonly property bool sums: Extras.on("sums")
    readonly property bool answers: !menu && ["convert", "citytime", "define", "findfiles", "graph", "solver"].some(id => Extras.on(id))
    readonly property bool ends: !menu && Extras.on("endapp") && /^(end|kill|quit)( |$)/i.test(query)
    readonly property bool more: !menu && LaunchMore.any          // see LaunchMore.qml
    readonly property bool clip: !menu && query.startsWith(";")
    readonly property bool emoji: !menu && query.startsWith(":")
    onEmojiChanged: if (emoji) Clips.loadEmojis()
    readonly property string calcResult: {
        if (!calc) return "";
        const expr = (sums ? query.slice(1).replace(/\bans\b/g, "(" + (Answers.sums[0]?.a ?? "0") + ")") : query.slice(1)).replace(/\^/g, "**").replace(/,/g, ".");
        if (!/^[0-9+\-*/().%\s*]*$/.test(expr) || expr.trim() === "") return "";
        try { const v = Function("'use strict'; return (" + expr + ")")(); return Number.isFinite(v) ? String(+v.toFixed(10)) : "" }
        catch (e) { return "" }
    }

    Component.onCompleted: { if (!menu) Flows.load(); if (!menu || menu === "project") Projects.load(); if (answers && Answers.files) Answers.start(); if (more) LaunchMore.open() }
    Component.onDestruction: { if (answers) Answers.query = ""; if (more || Extras.on("uninstall")) LaunchMore.close() }
    Connections { target: root.more ? LaunchMore : null; function onNow(e) { root.launch({ kind: "app", data: e }) } }

    // ---------- menus ----------
    // the panel is gone by the time the command looks at the screen
    function later(args) { Lumen.close(); Quickshell.execDetached(["sh", "-c", "sleep 0.45; exec \"$@\"", "sh", Lumen.home + "/.local/bin/lumen-do"].concat(args)) }
    readonly property var recordings: Sys.recording
        ? [{ name: "Stop recording", comment: Sys.recTime, icon: "stop_circle", run: () => { Lumen.close(); Sys.toggleRecording() } }]
        : [{ name: "Record the screen", comment: "With sound", icon: "screen_record", run: () => later(["record"]) },
           { name: "Record the screen and microphone", comment: "With sound", icon: "mic", run: () => later(["record", "mic"]) },
           { name: "Record the screen, silent", comment: "No sound", icon: "volume_off", run: () => later(["record", "silent"]) },
           { name: "Record an area", comment: "With sound", icon: "screenshot_region", run: () => later(["record", "sound", "area"]) },
           ...(Extras.on("recwindow") ? [{ name: "Record one window", comment: "Click it. Leave it where it is while it records", icon: "select_window", run: () => later(["record", "sound", "window"]) }] : [])]
    readonly property var menus: ({
        capture: [{ name: "Screenshot", comment: "An area, a window or the screen", icon: "screenshot_region", run: () => later(["snap"]) },
                  { name: "Screenshot to draw on", comment: "Arrows, boxes, blur, text", icon: "draw", run: () => Draw.start() },
                  { name: "Screenshot of the whole screen", comment: "", icon: "screenshot_monitor", run: () => later(["snap", "fullscreen"]) },
                  ...recordings,
                  { name: "Copy text from the screen", comment: "", icon: "document_scanner", run: () => later(["ocr"]) },
                  { name: "Read a QR code", comment: "Copies what it says", icon: "qr_code_scanner", run: () => later(["qr"]) },
                  { name: "Pick a colour", comment: "Copies it", icon: "colorize", run: () => later(["color"]) }],
        record: recordings,
        share: [{ name: "Share the clipboard", comment: "With LocalSend, to a device near you", icon: "content_paste", run: () => later(["share", "clipboard"]) },
                { name: "Share files", comment: "", icon: "draft", run: () => later(["share", "file"]) },
                { name: "Share a folder", comment: "", icon: "folder", run: () => later(["share", "folder"]) },
                { name: "Receive", comment: "Opens LocalSend", icon: "download", run: () => later(["share", "receive"]) }]
    })
    readonly property var menuLooks: ({ capture: ["screenshot_region", "Capture"], record: ["screen_record", "Record"], share: ["ios_share", "Share"],
                                       reminder: ["alarm", "15 tea   1h30 call   18:30 dinner"],
                                       task: ["add_task", "Add a task, like: math homework friday 5pm"],
                                       focus: ["timer", "How many minutes?"],
                                       project: ["folder_code", "Which project?   Shift+Enter opens the folder"] })
    // what Pigeon makes of the words, while they're typed
    property var read: null
    property string readOf: ""
    onQueryChanged: { if (menu === "task") reading.restart(); if (answers) Answers.query = query; if (more) LaunchMore.query = query; if (ends) Answers.ending = "" }
    Timer { id: reading; interval: 180; onTriggered: if (preview.running) restart(); else if (root.query.trim()) { preview.text = root.query.trim(); preview.running = true } }
    Process {
        id: preview
        property string text
        command: ["timeout", "10", "pigeon", "todo", "preview", "--json", "--", text]
        stdout: StdioCollector { id: previewOut }
        onExited: code => { try { root.read = code === 0 ? JSON.parse(previewOut.text) : null } catch (e) { root.read = null } root.readOf = text }
    }
    function taskNote() {
        const r = read, line = query.trim();
        if (!r || readOf !== line) return "Enter adds it";
        const d = r.due ? new Date(r.due.slice(0, 10) + "T12:00") : null, time = (r.due || "").slice(11, 16);
        return [d ? Qt.formatDate(d, "dddd d MMMM") + (time ? " at " + time : "") : "No date", r.repeat ? "repeats " + r.repeat : "", r.list ? "in " + r.list : ""].filter(x => x).join(", ");
    }
    property var reminders: []
    Process {
        id: remindersProc
        running: root.menu === "reminder"
        command: [Lumen.home + "/.local/bin/lumen-do", "reminders"]
        stdout: StdioCollector { onStreamFinished: { try { root.reminders = JSON.parse(text).reminders || [] } catch (e) {} } }
    }
    function focusRow(min) {
        const at = new Date(Date.now() + min * 60000);
        return { kind: "cmd", data: { name: "Focus for " + min + (min === 1 ? " minute" : " minutes"), comment: "Until " + Theme.time(at) + ". Notifications wait", icon: "timer", run: () => { Focus.start(min); Lumen.close() } } };
    }
    readonly property var menuResults: {
        const q = query.trim().toLowerCase();
        if (menu === "focus") {
            const min = FocusRules.minutes(q);
            if (q) return min ? [focusRow(min)] : [];
            if (!Focus.on) return [25, 50, 15, 5].map(focusRow);
            return [Focus.paused ? { name: "Go on", comment: "", icon: "play_arrow", run: () => { Focus.resume(); Lumen.close() } }
                                 : { name: "Pause", comment: "Notifications come through again", icon: "pause", run: () => { Focus.pause(); Lumen.close() } },
                    { name: "5 more minutes", comment: "", icon: "more_time", run: () => { Focus.add(5); Lumen.close() } },
                    { name: "Stop", comment: "", icon: "stop_circle", run: () => { Focus.stop(); Lumen.close() } }].map(x => ({ kind: "cmd", data: x }));
        }
        if (menu === "task") return q ? [{ kind: "cmd", data: { name: (readOf === query.trim() && read?.text) || query.trim(), comment: taskNote(), icon: "add_task", run: () => { Todo.add(query); Lumen.close() } } }] : [];
        if (menu === "project") return Projects.rows(q, Infinity).map(x => ({ kind: "project", data: x }));
        if (menu !== "reminder") return (menus[menu] ?? []).filter(x => q.split(/\s+/).every(w => x.name.toLowerCase().includes(w))).map(x => ({ kind: "cmd", data: x }));
        const now = new Date(), r = Remind.parse(query, now), out = [];
        if (r) {
            const at = new Date(now.getTime() + r.minutes * 60000);
            out.push({ kind: "cmd", data: { name: r.text || "Reminder", comment: "In " + Remind.length(r.minutes) + ", at " + Qt.formatDateTime(at, at.getDate() === now.getDate() ? "HH:mm" : "HH:mm ddd"), icon: "alarm_add",
                                            run: () => { Lumen.close(); Quickshell.execDetached([Lumen.home + "/.local/bin/lumen-do", "remind", String(r.minutes), r.text]) } } });
        }
        if (q === "") for (const t of reminders)
            out.push({ kind: "reminder", data: { name: String(t.label), comment: "At " + t.atTime + ". Shift+Delete removes it", icon: "alarm", unit: String(t.unit) } });
        return out;
    }

    readonly property var commands: [
        { name: "Themes", comment: "Change the colour theme", icon: "palette", run: () => Lumen.openStudio("themes") },
        { name: "Wallpapers", comment: "Pick a wallpaper", icon: "image", run: () => Lumen.openStudio("walls") },
        { name: "Discover wallpapers", comment: "Download new wallpapers", icon: "travel_explore", run: () => Lumen.openStudio("discover") },
        { name: "App store", comment: "Install apps", icon: "storefront", run: () => Lumen.openStudio("apps") },
        { name: "Random wallpaper", comment: "Shuffle", icon: "shuffle", run: () => { Lumen.close(); Lumen.lumen(["wall", "random"]) } },
        { name: "Overview", comment: "Every workspace and window", icon: "grid_view", run: () => Lumen.toggle("overview") },
        { name: "Clipboard", comment: "What you copied", icon: "content_paste", run: () => input.text = ";" },
        { name: "Emoji", comment: "Search and type one", icon: "mood", run: () => input.text = ":" },
        { name: "Clear clipboard history", comment: "Forget everything copied", icon: "delete_sweep", run: () => { Clips.clear(); Lumen.close() } },
        { name: "Capture", comment: "Screenshots, recording, text, QR codes, colours", icon: "screenshot_region", run: () => Lumen.openMenu("capture") },
        { name: "Add a task", comment: "To your to-do list", icon: "add_task", run: () => Lumen.openMenu("task") },
        { name: "Reminders", comment: "Set one or see them", icon: "alarm", run: () => Lumen.openMenu("reminder") },
        { name: "Focus timer", comment: "Counts down in the island, notifications wait", icon: "timer", run: () => Lumen.openMenu("focus") },
        { name: "Settings", comment: "Lumen and your computer", icon: "settings", run: () => Lumen.openSettings("") },
        { name: "Ask", comment: "Type what you want and it happens", icon: "chat", run: () => Lumen.toggle("ask") },
        { name: "Forum", comment: Forum.on ? "Chats and threads" : "Chat with others who use Lumen", keywords: ["chat", "messages", "dm"], icon: "forum", run: () => Lumen.toggle("forum") },
        { name: "Scenes", comment: "Switch your whole desktop at once", icon: "layers", run: () => Lumen.toggle("scenes") },
        { name: "Widgets", comment: "On the wallpaper", icon: "widgets", run: () => Lumen.openStudio("widgets") },
        { name: "Projects", comment: "Open one in a terminal", icon: "folder_code", run: () => Lumen.openMenu("project") },
        { name: "Hide this window", comment: "It keeps running. Click it in the island to bring it back", icon: "visibility_off", run: () => { Lumen.close(); Hidden.hideActive() } },
        { name: "Fonts and style", comment: "How the island looks", icon: "style", run: () => Lumen.openStudio("settings/style") },
        { name: "Game mode", comment: "No blur, animations or widgets", icon: "sports_esports", run: () => { Lumen.close(); Game.toggle() } },
        { name: "Low power", comment: LowPower.on ? "On. Turn it off" : "Makes the battery last longer", icon: "energy_savings_leaf", run: () => { Lumen.close(); LowPower.toggle() } },
        { name: Zen.name, comment: Zen.on ? "On. Leave it" : "Calm music, no distractions", keywords: ["study", "calm"], icon: "spa", run: () => { Lumen.close(); Zen.toggle() } },
        { name: "Lock", comment: "Lock the screen", icon: "lock", run: () => Lumen.lock() },
        { name: "Power", comment: "Sleep, restart, shut down", icon: "power_settings_new", run: () => Lumen.toggle("power") }
    ].concat(Actions.LIST.filter(a => a.extra && Extras.on(a.extra)).map(a => ({ name: a.name, comment: "From Extras", icon: a.icon, run: () => Action.later(a.id) }))).concat(Extras.tools.map(e => ({ name: e.name, comment: e.about, icon: e.icon, run: () => { Lumen.close(); Extras.toggle(e.id) } })))
     .concat(Extras.acts.map(a => ({ name: a.name, comment: a.about ?? "", icon: a.icon, run: () => Extras.perform(a.extra, a.id) })))

    function score(e, q) {
        const n = (e.name || "").toLowerCase();
        if (n.startsWith(q)) return 100 - n.length / 100;
        if (n.split(/\s+/).some(w => w.startsWith(q))) return 80;
        if (n.includes(q)) return 60;
        const extra = ((e.genericName || "") + " " + (e.keywords || []).join(" ") + " " + (e.comment || "")).toLowerCase();
        if (extra.includes(q)) return 30;
        return 0;
    }

    // What's on screen. Answers can come after the words were typed (Relay takes a second or two): then nothing
    // that's already there moves, and the highlight stays on its row.
    property var results: []
    property string resultsOf
    onFoundChanged: {
        const late = resultsOf === menu + " " + query, old = results, at = list.currentIndex, y = list.contentY;
        const now = late && !menu ? Rules.settle(old, found) : found;
        resultsOf = menu + " " + query; results = now;
        // the list takes in what changed now, and moves its highlight along: later it would undo what's picked below and in the box
        if (Motion.on) list.forceLayout();
        if (!late) { if (Motion.on) list.positionViewAtBeginning(); return }
        list.highlightMoveDuration = 0;
        list.currentIndex = Extras.on("uninstall") && LaunchMore.removing ? 0 : menu && at === 0 ? Math.min(0, now.length - 1) : Rules.follow(old, at, now, menu || clip);
        list.contentY = Math.max(0, Math.min(y, list.contentHeight - list.height));
        list.highlightMoveDuration = 140;
    }
    // only a mouse that moves: rows also come and go under one that lies still
    property point mouse: Qt.point(-1, -1)
    function hover(area, i) {
        const p = area.mapToItem(null, area.mouseX, area.mouseY), was = mouse;
        if (Math.abs(p.x - was.x) < 1 && Math.abs(p.y - was.y) < 1) return;
        mouse = Qt.point(p.x, p.y);
        if (was.x >= 0 && i !== list.currentIndex) pick(i);
    }
    function pick(i) { Flows.want = null; list.currentIndex = i }

    readonly property var found: {
        if (menu) return menuResults;
        const q = query.trim().toLowerCase();
        if (calc) return sums ? Answers.sumRows(q.slice(1).trim()) : [];
        if (Extras.on("uninstall") && LaunchMore.removing) return LaunchMore.removeRows;
        if (more && LaunchMore.alone) return LaunchMore.alone;
        if (ends) return endRows(q.replace(/^\S+\s*/, ""));
        if (clip) {
            const c = q.slice(1).trim();
            const pics = !Clips.pics ? [] : Clips.pictures.filter(p => (p.text + " picture").toLowerCase().includes(c)).slice(0, c ? 20 : 4).map(p => ({ kind: "cmd", data: { id: p.file, name: p.text.slice(0, 200) || "Picture", comment: "Picture, " + Clips.clock(p.at), icon: "image", picture: p.file, run: () => { Clips.copyPicture(p); Lumen.close() } } }));
            return pics.concat(Clips.items.filter(t => t.toLowerCase().includes(c))
                .map(t => ({ kind: "clip", data: { name: t.trim().replace(/\s+/g, " ").slice(0, 200), comment: "", icon: "content_paste", text: t } })));
        }
        if (emoji) {
            const words = q.slice(1).split(/\s+/).filter(w => w);
            return Clips.emojis.filter(e => words.every(w => e.k.includes(w))).slice(0, 60)
                .map(e => ({ kind: "emoji", data: { name: e.k, comment: "", icon: "", text: e.e } }));
        }
        if (q.startsWith("/")) {
            const c = q.slice(1);
            return commands.filter(x => x.name.toLowerCase().includes(c)).map(x => ({ kind: "cmd", data: x }));
        }
        const raw = DesktopEntries.applications.values.filter(e => !e.noDisplay), apps = AppLooks.any ? AppLooks.list(raw) : raw;
        let out, weak = [];
        if (q === "") { out = apps.slice().sort((a, b) => a.name.localeCompare(b.name)); if (Extras.on("learnhour")) out = LaunchMore.byHour(out) }
        else {
            const hits = apps.map(e => ({ e, s: score(e, q) })).filter(x => x.s > 0).sort((a, b) => b.s - a.s);
            out = hits.filter(x => x.s >= 60).map(x => x.e); weak = hits.filter(x => x.s < 60).map(x => x.e);
        }
        const app = e => ({ kind: "app", data: e }), own = more ? LaunchMore.keyed : null;
        if (own) { out = [AppLooks.any ? AppLooks.look(own) : own, ...out.filter(e => e.id !== own.id)]; weak = weak.filter(e => e.id !== own.id) }
        const mine = more && q !== "" ? LaunchMore.filesOf(out[0]) : [];
        // open windows come after apps with that name, before looser matches
        const wins = q.length < 2 ? [] : Hyprland.toplevels.values
            .filter(t => ((t.title || "") + " " + (t.wayland?.appId ?? "")).toLowerCase().includes(q)).slice(0, 8)
            .map(t => ({ kind: "win", data: { name: t.title || t.wayland?.appId || "Window", comment: Hidden.isHidden(t) ? "Hidden. Enter brings it back" : "Open on workspace " + (t.workspace?.name ?? "?"),
                                              icon: DesktopEntries.heuristicLookup(t.wayland?.appId ?? "")?.icon ?? t.wayland?.appId ?? "", address: t.address } }));
        const cmds = q === "" ? [] : commands.filter(x => x.name.toLowerCase().includes(q)).map(x => ({ kind: "cmd", data: x }));
        const scenes = q.length < 2 ? [] : Scenes.all.filter(s => s.name.toLowerCase().includes(q) || ("scene " + s.name.toLowerCase()).startsWith(q)).slice(0, 6)
            .map(s => ({ kind: "cmd", data: { name: s.name, comment: "Scene", icon: "layers", run: () => { try { Scenes.use(s.name) } catch (e) {} } } }));
        const flows = q.length < 2 ? [] : Flows.rows(q).map(x => ({ kind: "cmd", data: x }));
        const projects = q.length < 2 ? [] : Projects.rows(q, 4).map(x => ({ kind: "project", data: x }));
        const focus = FocusRules.typed(q);   // "focus 40"
        return [...(answers ? Answers.rows : []), ...(focus ? [focusRow(focus)] : []), ...out.slice(0, 1).map(app), ...mine, ...out.slice(1, 50).map(app), ...(more ? LaunchMore.snipRows(q, false) : []), ...scenes, ...wins, ...flows, ...projects, ...(more && WinLog.wanted ? WinLog.groupRows(q) : []), ...(more ? [...LaunchMore.markRows, ...LaunchMore.noteRows] : []), ...(answers ? Answers.fileRows : []), ...(Extras.on("findset") ? Answers.settingRows(q) : []), ...weak.slice(0, 50).map(app), ...cmds];
    }
    // "end discord": the open windows, and it asks before it does it
    function endRows(q) {
        return Hyprland.toplevels.values.filter(t => (t.title + " " + Hidden.name(t) + " " + Hidden.app(t)).toLowerCase().includes(q)).slice(0, 12).map(t => {
            const sure = Answers.ending === t.address;
            return { kind: "cmd", data: { id: t.address, name: sure ? "End " + Hidden.name(t) + "?" : Hidden.name(t), comment: sure ? "What isn't saved is gone. Enter again ends it" : t.title, icon: sure ? "warning" : "cancel",
                run: () => { if (!sure) { Answers.ending = t.address; return } Answers.ending = ""; Lumen.close(); if (Hidden.ok(t.address)) Lumen.dispatch(`hl.dsp.window.kill({ window = "address:0x${t.address}" })`) } } };
        });
    }

    function launch(r, other) {   // other: Shift is down
        if (!r || Lumen.panel !== "launcher") return;   // a second Enter while it closes does nothing
        Flows.want = null;
        if (r.kind === "cmd") { r.data.run(other); return; }
        if (r.kind === "reminder") return;
        if (r.kind === "project") { Lumen.close(); if (!other && Extras.on("projectspace")) { Extras.act("projectspace", r.data.path); return } Quickshell.execDetached(other ? ["xdg-open", r.data.path] : ["foot", "-D", r.data.path]); return }
        if (r.kind === "win" && Hidden.wins.some(t => t.address === r.data.address)) { Lumen.close(); Hidden.show(r.data.address); return }
        if (r.kind === "win") { Lumen.closeThen("hl.dsp.focus({ window = \"address:0x" + r.data.address + "\" })"); return }
        if (r.kind === "clip") { Quickshell.clipboardText = r.data.text; Lumen.close(); return }
        if (r.kind === "emoji") {   // copied, and typed into the window you came from
            Quickshell.clipboardText = r.data.text; Lumen.close();
            Quickshell.execDetached(["sh", "-c", "sleep 0.25; exec wtype -- \"$1\"", "sh", r.data.text]);
            return;
        }
        const e = r.data;
        if (Extras.on("learnhour")) LaunchMore.learn(e.id);
        Lumen.close();
        if (e.runInTerminal) Quickshell.execDetached(["foot", "-e"].concat(e.command));
        else e.execute();
    }

    ColumnLayout {
        anchors { fill: parent; margins: 14 }
        spacing: 8

        // search field
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: Theme.r(23)
            color: Theme.alpha(Theme.text, 0.07)
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                spacing: 10
                Icon { name: root.menu ? root.menuLooks[root.menu][0] : root.calc ? "calculate" : root.clip ? "content_paste" : root.emoji ? "mood" : "search"; color: Theme.accent; size: 21 }
                TextInput {
                    id: input
                    Layout.fillWidth: true
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: Theme.px(16)
                    selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                    clip: true
                    focus: true
                    Component.onCompleted: { text = Lumen.launcherStart; forceActiveFocus() }
                    // Search in English even if the keyboard was left on Korean. Waits a moment so the box has focus first.
                    Timer { interval: 60; running: true; onTriggered: Quickshell.execDetached(["fcitx5-remote", "-c"]) }
                    onTextChanged: { Flows.want = null; if (Extras.on("uninstall")) LaunchMore.removing = null; root.query = text; list.currentIndex = root.calc && root.sums ? -1 : 0 }
                    Loader { id: secret; active: Extras.on("secretcode"); source: "extras/SecretKeys.qml" }
                    Keys.forwardTo: secret.item ? [secret.item] : []
                    Keys.onDownPressed: root.pick(Math.min(list.currentIndex + 1, list.count - 1))
                    Keys.onUpPressed: root.pick(Math.max(list.currentIndex - 1, Math.min(0, list.count - 1)))
                    Keys.onTabPressed: root.pick(Math.min(list.currentIndex + 1, list.count - 1))
                    Keys.onPressed: e => {
                        const r = root.results[list.currentIndex];
                        if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier) && r?.kind === "app" && Extras.on("uninstall")) { LaunchMore.remove(r.data); e.accepted = true; return }
                        if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier) && r?.kind === "clip") { Clips.forget(r.data.text); e.accepted = true }
                        if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier) && r?.kind === "reminder") {
                            Quickshell.execDetached([Lumen.home + "/.local/bin/lumen-do", "forget-reminder", r.data.unit]);
                            root.reminders = root.reminders.filter(t => t.unit !== r.data.unit); e.accepted = true;
                        }
                    }
                    Keys.onReturnPressed: e => {
                        if (root.calc && root.calcResult !== "" && !(root.sums && list.currentIndex >= 0)) { const r = root.calcResult; if (root.sums) Answers.addSum(root.query.slice(1), r); Quickshell.clipboardText = r; Lumen.close() }     // kept first: "ans" is another number after that
                        else root.launch(root.results[list.currentIndex], e.modifiers & Qt.ShiftModifier);
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !input.text
                        text: root.menu ? root.menuLooks[root.menu][1] : "Search apps…   = calculate   ; copied   : emoji   / commands"
                        color: Theme.muted
                        font: input.font
                    }
                }
                Label {
                    visible: root.calc
                    text: root.calcResult !== "" ? "= " + root.calcResult : ""
                    color: Theme.accent; font.pixelSize: Theme.px(18); font.weight: Font.DemiBold
                }
            }
        }

        Label {
            id: hint
            visible: root.calc || (list.count === 0 && (root.clip || root.emoji || root.menu !== ""))
            text: root.menu === "task" ? "A day, a time or \"every week\" at the end is understood" : root.menu === "reminder" ? (root.query.trim() ? "Start with minutes or a time" : "How long, then what for") : root.menu === "focus" ? "A number of minutes, up to 240" : root.menu ? "No match" : root.clip ? (Clips.items.length ? "No match" : "Nothing copied yet") : root.emoji ? "No match" : root.calcResult !== "" ? "Enter copies the answer" : "Type a sum, like =12*4.5"
            color: Theme.muted; font.pixelSize: Theme.px(12)
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 32
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.calc || root.sums
            clip: true
            model: Motion.on ? smooth : root.results
            // Smooth: rows that stay slide to their new place, new ones come in and the others go, without holding up what you type
            ScriptModel { id: smooth; objectProp: "k"; values: { if (!Motion.on) return []; const n = {}; return root.results.map(r => { const k = Rules.key(r), i = n[k] = (n[k] ?? 0) + 1; return { k: k + "\n" + i + "\n" + r.data.name + "\n" + (r.data.comment ?? ""), kind: r.kind, data: r.data } }) } }
            add: Transition { enabled: Motion.on; ParallelAnimation { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.quick } NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Motion.quick; easing.type: Easing.OutQuint } } }
            remove: Transition { enabled: Motion.on; NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
            displaced: Transition { enabled: Motion.on; ParallelAnimation { NumberAnimation { property: "y"; duration: Motion.move; easing.type: Easing.OutQuint } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 90 } } }
            move: displaced
            spacing: 2
            highlightMoveDuration: 140
            highlight: Rectangle { radius: Theme.r(14); color: Theme.alpha(Theme.accent, Motion.on ? 0 : 0.18) }
            // Smooth: it goes to where its row will be, not along with a row that's still sliding. So it stays on top while you type
            Rectangle {
                parent: list.contentItem; z: 0; visible: Motion.on && list.currentIndex >= 0 && list.currentIndex < root.results.length
                width: list.width; radius: Theme.r(14); color: Theme.alpha(Theme.accent, 0.18)
                function tall(r) { return r?.data.wrap ? 72 : 50 }
                height: tall(root.results[list.currentIndex])
                readonly property real goal: { let y = 0; for (let i = 0; i < list.currentIndex; i++) y += tall(root.results[i]) + list.spacing; return y }
                property real at: goal
                Behavior on at { enabled: Motion.on; SmoothedAnimation { velocity: -1; duration: Motion.quick } }
                y: list.originY + at
            }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: modelData.data.wrap ? 72 : 50
                RowLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 12
                    Item {
                        implicitWidth: 32; implicitHeight: 32
                        Text { visible: row.modelData.kind === "emoji"; anchors.centerIn: parent; textFormat: Text.PlainText; font.pixelSize: Theme.px(24)
                               text: row.modelData.kind === "emoji" ? row.modelData.data.text : "" }
                        IconImage {
                            anchors.fill: parent
                            visible: row.modelData.kind === "app" || row.modelData.kind === "win" || !!row.modelData.data.picture
                            source: visible ? AppLooks.image(row.modelData.data.picture || row.modelData.data.icon) : ""
                            asynchronous: true
                        }
                        Rectangle {
                            anchors.fill: parent; radius: Theme.r(10)
                            visible: row.modelData.kind === "cmd" && !row.modelData.data.picture || row.modelData.kind === "reminder" || row.modelData.kind === "clip" || row.modelData.kind === "project"
                            color: Theme.alpha(Theme.accent, 0.2)
                            Icon { anchors.centerIn: parent; name: row.modelData.data.icon ?? ""; color: Theme.accent; size: 19 }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label { text: row.modelData.data.name; font.pixelSize: Theme.px(row.modelData.data.wrap ? 13 : 14); Layout.fillWidth: true; wrapMode: row.modelData.data.wrap ? Text.WordWrap : Text.NoWrap; maximumLineCount: row.modelData.data.wrap ? 2 : 1
                                font.weight: row.ListView.isCurrentItem ? Font.DemiBold : Font.Normal }
                        Label {
                            text: row.modelData.data.comment || row.modelData.data.genericName || ""
                            visible: text !== ""; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.hover(this, row.index)
                    onPositionChanged: root.hover(this, row.index)
                    acceptedButtons: AppLooks.on ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                    onClicked: e => { if (e.button === Qt.RightButton) { if (row.modelData.kind === "app") AppLooks.open(row.modelData.data.id) } else root.launch(Motion.on ? root.results[row.index] ?? row.modelData : row.modelData) }
                }
            }
        }
    }
}
