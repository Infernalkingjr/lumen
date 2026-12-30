//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Lumen: a dynamic-island shell. See ~/.local/bin/lumen for the theme/wallpaper side.
ShellRoot {
    Background {}
    DesktopWidgets {}
    Island {}
    SceneMorph {}
    ExtraHost {}
    AskMark {}
    LazyLoader { active: Zen.entering; ZenStart {} }
    LazyLoader { active: Zen.on; ZenCover {} }
    LazyLoader { active: Draw.on; DrawWindow {} }
    LazyLoader { active: Lumen.settingsOpen; SettingsWindow {} }
    LazyLoader { active: Forum.windowOpen; ForumWindow {} }
    LazyLoader { active: Prefs.dock; Dock {} }
    Component.onCompleted: { Clips.items; Updates.mine; DayNight.now; Focus.on; Hidden.wins; Scroll.pad; Scenes.loaded; Computer.loaded; Switcher.at; Forum.on; Action.key; Zen.on } // singletons wake up when first used, and this one has to watch from the start

    // Keybinds call these:  qs -c lumen ipc call lumen <function>
    IpcHandler {
        target: "lumen"
        function launcher(): void { Lumen.openLauncher("") }
        function clipboard(): void { Lumen.openLauncher(";") }
        function emoji(): void { Lumen.openLauncher(":") }
        // the record key stops a recording if one is running
        function menu(name: string): void { if (name === "record" && Sys.recording) Sys.toggleRecording(); else Lumen.openMenu(name) }
        function overview(): void { Lumen.toggle("overview") }
        function whatsnew(): void { Lumen.toggle("whatsnew") }
        function welcome(): void { Lumen.toggle("welcome") }
        // minutes, or "stop", "pause", "resume". Nothing opens the menu
        function focus(what: string): void {
            if (what === "stop") Focus.stop(); else if (what === "pause") Focus.pause(); else if (what === "resume") Focus.resume();
            else if (Number(what) > 0) Focus.start(Math.round(Number(what))); else Lumen.openMenu("focus");
        }
        function draw(): void { Draw.start() }
        function windows(): void { Switcher.step(1); Switcher.stay = true }
        function ask(): void { Lumen.toggle("ask") }
        function forum(): void { Lumen.toggle("forum") }
        function settings(page: string): void { Lumen.openSettings(page) }
        function scenes(): void { Lumen.toggle("scenes") }
        function scene(name: string): void { Scenes.command("use", name, "") }
        function control(): void { Lumen.toggle("control") }
        function hide(): void { Hidden.hideActive() }
        function unhide(): void { Hidden.showLast() }
        function style(id: string): void { Prefs.setStyle(id) }
        function action(what: string): void { Action.act(what === "hold" ? Prefs.actionHold : Prefs.actionTap) }
        // `lumen extra`: open or close a tool, or turn an extra on or off
        function extra(what: string, id: string): void { if (what === "open") Extras.toggle(id); else if (what === "do") Extras.perform(id.split(".")[0], id.split(".")[1] ?? ""); else Extras.setOn(id, what === "on") }
        function dock(): void { Prefs.set("dock", !Prefs.dock) }
        function wifi(): void { Lumen.openControl("wifi") }
        function bluetooth(): void { Lumen.openControl("bluetooth") }
        function sound(): void { Lumen.openControl("sound") }
        function power(): void { Lumen.toggle("power") }
        function studio(tab: string): void { Lumen.openStudio(tab || "themes") }
        function close(): void { Lumen.close() }
        function dnd(): void { Lumen.dnd = !Lumen.dnd }
        function island(): void { Lumen.islandHidden = !Lumen.islandHidden }
        function caffeine(): void { Sys.setCaffeine(!Sys.caffeine) }
        function notifAct(): void { Notifs.act() }
        function notifDismiss(): void { Notifs.dismissNewest() }
        function notifClear(): void { Notifs.clearAll() }
        function brightness(): void { Sys.readBrightness(); Lumen.osdRequested("brightness") }
        function game(): void { Game.toggle() }
        function lowpower(): void { LowPower.toggle() }
        function zen(): void { Zen.toggle() }
        function lowpowerSync(): void { LowPower.sync() }
        function gameSync(): void { Game.sync() }
        function widgets(): void { Desktop.toggleAll() }
    }

    // another shell's bar came back over the island. `lumen otherbar` knows if that's one to close. At most 5 times: then something really wants it
    Connections {
        property int times: 0
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "openlayer" || !/^[a-z]+-bar$/.test(e.data) || e.data.startsWith("lumen") || times >= 5) return;
            times++; Quickshell.execDetached([Lumen.bin, "otherbar", e.data]);
        }
    }

    // `lumen get` and `lumen set`
    IpcHandler {
        target: "settings"
        function read(): string { return JSON.stringify(Settings.read()) }
        function change(key: string, id: string, value: string): string { return Settings.change(key, id, value) }
        function scene(what: string, name: string, to: string): string { return Scenes.command(what, name, to) }
        function ask(text: string): string { return Ask.command(text) }
        function asked(): string { return JSON.stringify({ phase: Ask.phase, say: Ask.say, did: Ask.did.map(a => a.say), found: Ask.found.map(f => f.path), undo: Ask.canUndo }) }
        // for the tests: what the island and the music widget show
        function music(): string { return JSON.stringify([Play.title, Play.playing, Play.shown]) }
        // for the tests: the forum
        function forum(what: string, arg: string): string { return Forum.command(what, arg) }
        // for the tests: the computer's settings
        function computer(what: string, name: string, value: string): string {
            if (what === "set") Computer.set(name, JSON.parse(value)); else if (what === "screen") Computer.tryScreen(name, JSON.parse(value)); else if (what === "keep") Computer.keepScreen(); else if (what === "back") Computer.backScreen(); else if (what === "reset") Computer.reset();
            return JSON.stringify({ saved: Computer.saved, now: Computer.now, trying: Computer.trying !== null });
        }
        function layout(what: string, name: string, to: string): string { return Layouts.command(what, name, to) }
    }

    // Other apps talk to this one, usually through `lumen activity|widget|notify`.
    // Data is JSON text, checked in AppSchema.js. See docs/API.md.
    IpcHandler {
        id: appsIpc
        target: "apps"
        function activity(app: string, json: string): string { return Apps.setActivity(app, json) }
        function activityClear(app: string): string { Apps.clearActivity(app); return "ok" }
        function widget(app: string, json: string): string { return Apps.setWidget(app, json) }
        function widgetClear(app: string): string { Apps.clearWidget(app); return "ok" }
        function notify(app: string, json: string): string { return Apps.notify(app, json) }
        function notifyClear(app: string, id: string): string { Apps.clearNotif(app, id); return "ok" }
        function list(): string { return Apps.describe() }
        // someone pressed a button: {"app","action","from","id"}
        signal action(event: string)
    }
    Connections { target: Apps; function onActionTriggered(event) { appsIpc.action(event) } }
}
