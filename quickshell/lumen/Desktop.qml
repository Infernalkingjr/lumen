pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The widgets on the wallpaper: which are on, where they sit, and the to-do list.
// Saved in ~/.config/lumen/desktop.json. The to-do list is in Todo.qml.
Singleton {
    id: root

    property bool on: true
    property var places: ({})        // widget id → { on, x, y }
    property bool loaded: false      // desktop.json was read, so saving can't lose anything
    property var appsOff: []         // connected apps the user switched off
    property bool covered: false     // set by DesktopWidgets: windows hide the wallpaper

    // Pigeon is an app of its own. Without it, its widgets aren't there.
    property bool pigeon: false
    function lookForPigeon() { bird.reload() }
    FileView { id: bird; path: Lumen.home + "/.local/bin/pigeon"; blockLoading: true; printErrors: false; onLoaded: root.pigeon = true; onLoadFailed: root.pigeon = false }
    readonly property var fromPigeon: ["calendar", "news", "mail"]
    readonly property var builtin: made.filter(w => pigeon || !fromPigeon.includes(w.id))
    readonly property var made: [
        { id: "clock",    icon: "schedule",       name: "Clock",       about: "Time and date" },
        { id: "calendar", icon: "calendar_month", name: "Calendar",    about: "Today and tomorrow, from Pigeon" },
        { id: "todo",     icon: "checklist",      name: "To-do",       about: "A short list you can tick off" },
        { id: "music",    icon: "music_note",     name: "Now playing", about: "Whatever is playing" },
        { id: "stats",    icon: "monitoring",     name: "System",      about: "Processor, memory, heat" },
        { id: "weather",  icon: "partly_cloudy_day", name: "Weather",  about: "Today and the week, for a town you type in" },
        { id: "month",    icon: "date_range",     name: "Month",       about: "A small month calendar" },
        { id: "news",     icon: "newspaper",      name: "News",        about: "The feeds you follow in Pigeon" },
        { id: "mail",     icon: "mail",           name: "Mail",        about: "Unread mail in your Pigeon inbox" },
        { id: "photo",    icon: "image",          name: "Photo",       about: "A picture, or a folder of them" },
        { id: "shortcuts", icon: "apps",          name: "Shortcuts",   about: "Apps you pick" },
    ]
    readonly property var extra: ["calendar", "weather", "month", "news", "mail", "phone", "birthdays", "photo", "shortcuts", "smp", "calls"]   // off until switched on
    // how a widget can look. Apps' widgets only have the first one
    readonly property var looks: [
        { id: "card", name: "Card" }, { id: "bare", name: "Bare" }, { id: "glass", name: "Glass" }, { id: "tile", name: "Tile" }, { id: "board", name: "Board" }
    ]
    property string town: ""         // for the weather
    property bool mailNames: false   // mail: only who it's from
    property string photo: ""        // a picture or a folder
    property var shortcuts: []       // ids of apps
    property var callPeople: []      // ids of contacts
    property bool callNumbers: false // calls: show phone numbers
    function setCallPeople(l) { callPeople = l; save.restart(); looked("calls") }
    function setCallNumbers(v) { callNumbers = v; save.restart() }
    function setMailNames(v) { mailNames = v; save.restart() }
    function setPhoto(p) { photo = p.slice(0, 4096); save.restart() }
    function setShortcuts(l) { shortcuts = l; save.restart(); looked("shortcuts") }
    // every widget there is: built in, then one per app that sent one
    readonly property var all: builtin.concat(Extras.widgets).concat(Object.values(Apps.widgets).filter(w => !appsOff.includes(w.app))
        .map(w => ({ id: "app:" + w.app, icon: w.icon, name: w.title, about: "From " + (Apps.manifests[w.app]?.name ?? w.app), app: w.app })))

    function isOn(id) { return places[id]?.on ?? !(extra.includes(id) || Extras.get(id)) }
    function look(id) { return places[id]?.look ?? common }
    // when every widget that's on has been given the same look, one without a look gets it too
    readonly property string common: {
        const l = builtin.filter(w => isOn(w.id)).map(w => places[w.id]?.look);
        return l.length > 1 && l[0] && l.every(x => x === l[0]) ? l[0] : "card";
    }
    // the file a widget is in, for the way it looks
    readonly property var files: ({ clock: "ClockWidget.qml", calendar: "CalendarWidget.qml", todo: "TodoWidget.qml", music: "MusicWidget.qml", stats: "StatsWidget.qml", weather: "WeatherWidget.qml", month: "MonthWidget.qml" })
    function file(id, look) { const e = Extras.get(id); return e?.kind === "widget" ? "extras/" + e.file : look !== "card" ? "Look" + look[0].toUpperCase() + look.slice(1) + ".qml" : id.startsWith("app:") ? "AppWidget.qml" : files[id] ?? "LookCard.qml" }
    // an extra: widgets that sit in one place, in extras/Stack.qml, instead of each in its own
    property var stack: []
    readonly property bool stacking: isOn("stack")
    function stacks(id) { return stacking && id !== "stack" && id !== "clock" && !Extras.get(id)?.bare }
    function setStack(l) { stack = l; save.restart() }
    signal looked(string id)         // a widget changed size or appeared: make room for it
    function setLook(id, v) { patch(id, { look: v }); looked(id) }
    function setLooks(v) {
        const p = Object.assign({}, places);
        for (const w of builtin) p[w.id] = Object.assign({}, p[w.id], { look: v });
        places = p; save.restart(); looked("");
    }
    property bool newTown: false     // just typed: the widget will grow when the forecast is in
    function setTown(t) { town = t.trim().slice(0, 80); newTown = town !== ""; save.restart() }
    function patch(id, change) { places = Object.assign({}, places, { [id]: Object.assign({}, places[id], change) }); save.restart() }
    function setOn(id, v) { patch(id, v && builtin.some(w => w.id === id) && look(id) !== "card" ? { on: v, look: look(id) } : { on: v }); if (v) looked(id) }
    function place(id, x, y) { patch(id, { x: Math.round(x), y: Math.round(y) }) }
    function resetPlaces() {
        const p = {};
        for (const id in places) p[id] = Object.assign({ on: isOn(id) }, places[id].look ? { look: places[id].look } : {});
        places = p; save.restart();
    }
    // everything a layout sets at once (see Layouts.qml). What it doesn't name keeps its place
    function arrangement() { return { places: places, on: on, mailNames: mailNames } }
    function arrange(p, shown, names, whole) { arranged(); places = whole ? p : Object.assign({}, places, p); on = shown; mailNames = names; save.restart() }
    signal arranged()                // nothing may move out of the way now
    function toggleAll() { on = !on; save.restart() }
    function setApp(id, v) { appsOff = v ? appsOff.filter(a => a !== id) : [...appsOff.filter(a => a !== id), id]; save.restart() }

    FileView {
        id: file
        path: Lumen.home + "/.config/lumen/desktop.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: root.loaded = true   // no file yet
        onLoaded: {
            root.loaded = true;
            try {
                const j = JSON.parse(text());
                root.on = j.on !== false;
                const p = {};
                for (const id in (j.widgets || {})) {
                    const w = j.widgets[id];
                    p[id] = {};
                    if (typeof w.on === "boolean") p[id].on = w.on;
                    if (root.looks.some(l => l.id === w.look)) p[id].look = w.look;
                    if (Number.isFinite(w.x) && Number.isFinite(w.y)) { p[id].x = w.x; p[id].y = w.y }
                }
                root.places = p;
                root.town = typeof j.town === "string" ? j.town.slice(0, 80) : "";
                root.mailNames = j.mailNames === true;
                root.photo = typeof j.photo === "string" && j.photo.startsWith("/") ? j.photo : "";
                root.shortcuts = Array.isArray(j.shortcuts) ? j.shortcuts.filter(a => typeof a === "string").slice(0, 9) : [];
                root.callPeople = Array.isArray(j.callPeople) ? j.callPeople.filter(a => typeof a === "string").slice(0, 6) : [];
                root.callNumbers = j.callNumbers === true;
                root.stack = Array.isArray(j.stack) ? j.stack.filter(a => typeof a === "string").slice(0, 12) : [];
                root.appsOff = Array.isArray(j.appsOff) ? j.appsOff.filter(a => typeof a === "string") : [];
            } catch (e) { console.warn("lumen: bad desktop.json", e) }
        }
    }
    Timer {
        id: save
        interval: 300
        onTriggered: file.setText(JSON.stringify({ on: root.on, widgets: root.places, appsOff: root.appsOff, town: root.town,
                                                 mailNames: root.mailNames, photo: root.photo, shortcuts: root.shortcuts, callPeople: root.callPeople, callNumbers: root.callNumbers, stack: root.stack.length ? root.stack : undefined }, null, 2) + "\n")
    }
}
