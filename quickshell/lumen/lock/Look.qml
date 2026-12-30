pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Plan.js" as Plan

// What the lock screen looks like: read once from Lumen's files. A broken file leaves what's here.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    function read(f) { try { return JSON.parse(f.text()) ?? {} } catch (e) { return {} } }
    component Kept: FileView { blockLoading: true; printErrors: false }
    Kept { id: themeFile; path: root.home + "/.config/lumen/current-theme.json" }
    Kept { id: settingsFile; path: root.home + "/.config/lumen/settings.json" }
    Kept { id: extrasFile; path: root.home + "/.config/lumen/extras.json" }
    Kept { id: stateFile; path: root.home + "/.config/lumen/state.json" }
    Kept { id: infoFile; path: root.home + "/.cache/lumen/lock/info"; watchChanges: true; onFileChanged: reload() }
    readonly property var theme: read(themeFile)
    readonly property var settings: read(settingsFile)
    readonly property var extras: read(extrasFile)
    readonly property var extra: extras.lockscreen ?? {}
    function has(key) { return extra[key] !== false && !bare }
    // more extras for this lock (extras/round3.js). What they show is written by the shell, in small files next to `info`
    function on(id) { return extras[id]?.on === true }
    component Told: FileView { blockLoading: true; printErrors: false; watchChanges: true; onFileChanged: reload() }
    Told { id: bareFile; path: root.on("lockcalm") ? root.home + "/.cache/lumen/lock/bare" : "" }
    Told { id: photoFile; path: root.on("lockphoto") ? root.home + "/.cache/lumen/lock/photo" : "" }
    Told { id: cardsFile; path: root.on("lockcards") ? root.home + "/.cache/lumen/lock/cards" : "" }
    Told { id: focusFile; path: root.on("locktimer") ? root.home + "/.cache/lumen/focus.json" : "" }
    readonly property bool bare: on("lockcalm") && bareFile.text().trim() === "1"          // only the clock
    readonly property string photo: { const p = on("lockphoto") ? photoFile.text().trim() : ""; return p.startsWith(home + "/.cache/lumen/lock/photo-") && p.endsWith(".jpg") ? p : "" }
    readonly property var cards: { if (!on("lockcards") || bare) return []; const l = read(cardsFile); return Array.isArray(l) ? l.filter(c => typeof c?.title === "string" && typeof c.text === "string" && typeof c.icon === "string").slice(0, 4) : [] }
    readonly property var timer: on("locktimer") ? read(focusFile) : ({})
    // where things are, if somebody arranged them. Anything odd in there and it's as always
    Told { id: planFile; path: root.on("lockedit") ? root.home + "/.config/lumen/lock-plan.json" : "" }
    readonly property var plan: on("lockedit") ? Plan.clean(read(planFile)) : ({})
    function edge(mid, size, room, gap) { return Plan.edge(mid, size, room, gap) }
    function colour(name, other) { return /^#[0-9a-fA-F]{6}$/.test(theme[name]) ? theme[name] : other }

    readonly property color ground: settings.ink === "black" ? "#0b0b0c" : colour("bg", "#1a1b26")
    readonly property color text: colour("text", "#c0caf5")
    readonly property color subtext: colour("subtext", "#a9b1d6")
    readonly property color accent: colour("accent", "#7aa2f7")
    readonly property color accent2: colour("accent2", "#bb9af7")
    readonly property color red: colour("red", "#f7768e")

    readonly property string wallpaper: photo ? photo : typeof read(stateFile).wallpaper === "string" ? read(stateFile).wallpaper : ""
    readonly property string kind: { const p = wallpaper.toLowerCase(); return p.endsWith(".live.png") ? "live" : p.endsWith(".gif") ? "gif" : /\.(mp4|webm|mkv|mov|m4v)$/.test(p) ? "video" : "image" }
    readonly property bool calm: settings.animations === false || Quickshell.env("LUMEN_LOCK_CALM") === "1"
    readonly property bool moving: kind !== "image" && !calm
    function ms(n) { return calm ? 0 : n }

    function family(key) { return typeof settings[key] === "string" && settings[key] ? settings[key] : "Inter" }
    readonly property string font: family("font")
    readonly property string big: family("bigFont") === "Inter" ? "Inter Display" : family("bigFont")
    readonly property real bigScale: own[big]?.scale ?? 1
    readonly property real fontScale: own[font]?.scale ?? 1
    // the fonts that come with Lumen, as in Fonts.qml
    readonly property var own: ({ "Google Sans Flex Freeze": { files: ["FlexRounded-M", "FlexRounded-B"], at: "" }, "JetBrainsMono Nerd Font": { scale: 0.94 }, "CaskaydiaCove Nerd Font": { scale: 0.96 },
        "Space Mono": { scale: 0.9, files: ["SpaceMono-Regular", "SpaceMono-Bold"] }, "Monocraft": { scale: 0.92, files: ["Monocraft", "Monocraft-Bold"] }, "Pixelify Sans": { scale: 1.05, files: ["PixelifySans"] },
        "Jersey 10": { scale: 1.3, files: ["Jersey10-Regular"] }, "VT323": { scale: 1.25, files: ["VT323-Regular"] }, "Press Start 2P": { scale: 0.66, files: ["PressStart2P-Regular"] }, "Doto": { scale: 1.05, files: ["Doto"] },
        "Silkscreen": { scale: 0.86, files: ["Silkscreen-Regular", "Silkscreen-Bold"] }, "Bungee": { scale: 0.84, files: ["Bungee-Regular"] }, "Rubik Mono One": { scale: 0.72, files: ["RubikMonoOne-Regular"] } })
    Variants {
        model: [].concat(...(font === big ? [font] : [font, big]).map(f => (own[f]?.files ?? []).map(n => "file://" + home + "/.config/quickshell/lumen/fonts/" + (own[f].at ?? "extra/") + n + ".ttf")))
        Scope { required property string modelData; FontLoader { source: modelData } }
    }
    function r(n) { return settings.corners === "square" ? 0 : settings.corners === "soft" ? Math.min(n, 6 + n / 8) : n }
    readonly property bool clock12: settings.clock12 === true
    // where the island is, so it can come from there
    readonly property bool bottom: settings.place === "bottom"
    readonly property string side: settings.side ?? "center"
    readonly property bool attach: settings.attach !== false
    readonly property int bar: Number(settings.barSize) || 36

    readonly property string message: bare ? "" : typeof extra.message === "string" ? extra.message.slice(0, 90) : ""
    // the shell writes it for hyprlock, as markup
    readonly property string info: has("weather") || has("count") ? infoFile.text().trim().replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&") : ""
}
