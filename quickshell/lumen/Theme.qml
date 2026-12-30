pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "extras/Wear.js" as Wear
import "extras/styles.js" as Styles

// Colours come from ~/.config/lumen/current-theme.json, written by `lumen theme set`.
// Every colour animates, so switching themes fades instead of snapping.
Singleton {
    id: t

    property string name: "Tokyo Night"
    property bool dark: true
    property color bg: "#1a1b26"
    property color surface: "#24283b"
    property color surface2: "#2f3549"
    property color overlay: "#414868"
    property color text: "#c0caf5"
    property color subtext: "#a9b1d6"
    property color muted: "#565f89"
    property color accent: "#7aa2f7"
    property color accent2: "#bb9af7"
    property color accentFg: "#111111"
    property color red: "#f7768e"
    property color green: "#9ece6a"
    property color yellow: "#e0af68"
    property color blue: "#7aa2f7"
    property color magenta: "#bb9af7"
    property color cyan: "#7dcfff"

    readonly property string font: win98 ? "Liberation Sans" : Fonts.use(wears.font ?? Prefs.font)
    readonly property string bar: Fonts.use(wears.font ?? Prefs.barFont)                // the closed island
    readonly property string big: wears.font ? Fonts.use(wears.big ?? wears.font) : Prefs.bigFont === "Inter" ? "Inter Display" : Fonts.use(Prefs.bigFont) // clocks and big numbers
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string icons: "Material Symbols Rounded"
    readonly property int radius: Theme.r(18)
    readonly property int radiusSmall: 12
    readonly property int anim: ms(220)
    function ms(n) { return Prefs.animations && !LowPower.on ? n : 0 }                    // how long an animation takes
    readonly property real fontScale: Fonts.scale(wears.font ?? Prefs.font) * Prefs.textSize
    readonly property real barScale: Fonts.scale(wears.font ?? Prefs.barFont) * Prefs.textSize
    readonly property real bigScale: Fonts.scale(wears.big ?? wears.font ?? Prefs.bigFont)
    function px(n) { return Math.max(8, Math.round(n * fontScale)) }      // text in the island's menus
    function barPx(n) { return Math.max(8, Math.round(n * barScale)) }    // text in the closed island
    function bigPx(n) { return Math.round(n * bigScale) }
    // how round something is, for the chosen kind of corners
    function r(n) { return wears.r !== undefined ? Math.min(n, wears.r) : Prefs.corners === "square" ? 0 : Prefs.corners === "soft" ? Math.min(n, 6 + n / 8) : n }
    readonly property color ground: Prefs.ink === "black" && dark ? "#0b0b0c" : bg   // behind everything in the island
    // extras that change the colours, and what they change them for. Empty while they're all off
    readonly property bool win98: Extras.on("win98")
    readonly property string style: win98 ? "" : Styles.ORDER.find(s => Extras.on(s)) ?? ""      // a whole style, see extras/styles.js
    readonly property var wears: Styles.STYLES[style] ?? ({})
    readonly property var hollow: wears.hollow ?? false
    readonly property var outfit: ({ win98: win98, style: style, blind: Extras.on("colourblind") ? Extras.opt("colourblind", "kind") : "", contrast: Extras.on("contrast"),
                                     space: Extras.on("spaceaccent") ? Math.max(1, Hyprland.focusedWorkspace?.id ?? 1) : 0, sun: Extras.on("dayhue") ? tenth.at : -1,
                                     album: Extras.on("albumtheme") && Covers.on ? Covers.colours : [], ground: Extras.opt("albumtheme", "all") })
    // the time in tenths of an hour: colours that follow it move in steps nobody sees
    SystemClock { id: tenth; readonly property int at: hours * 10 + Math.floor(minutes / 6); precision: SystemClock.Minutes; enabled: Extras.on("dayhue") }
    readonly property string outfitName: JSON.stringify(outfit)
    onOutfitNameChanged: if (last && !previewing) take(last)
    // the time, in the chosen way. bare: without AM or PM, for the big clocks
    // the clock on the island and the desktop. An extra lets it lie, a few minutes ahead and never late: the same all through an hour, and the truth when you point at it
    function told(date) { if (!Extras.on("lyingclock")) return date; const h = Math.floor(date.getTime() / 3600000), by = Extras.opt("lyingclock", "by"); return new Date(date.getTime() + (by || 2 + (h * 7919) % 9) * 60000) }
    function time(date, bare, seconds) {
        if (!Prefs.clock12) return Qt.formatDateTime(date, seconds ? "HH:mm:ss" : "HH:mm");
        const s = Qt.formatDateTime(date, seconds ? "h:mm:ss AP" : "h:mm AP");
        return bare ? s.split(" ")[0] : s;
    }

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function mix(a, b, f) { return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, 1) }

    property int fade: 500
    // the theme maker shows its colours here without saving them
    property bool previewing: false
    property var last: null          // the one in the file
    function take(j) {
        if (!previewing) j = Wear.wear(j, outfit);
        const c = Object.assign({}, j, { accentFg: j.onAccent });
        for (const k of keys) if (c[k] !== undefined) t[k] = c[k];
        dark = c.dark ?? true;
    }
    function preview(j) { previewing = true; fade = 0; take(j) }
    function keep() { previewing = false; fade = 500; last = null }
    function endPreview() { if (!previewing) return; previewing = false; fade = 500; if (last) take(last) }

    readonly property var keys: ["bg", "surface", "surface2", "overlay", "text", "subtext", "muted", "accent", "accent2",
        "accentFg", "red", "green", "yellow", "blue", "magenta", "cyan"]

    Behavior on bg { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on surface { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on surface2 { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on overlay { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on text { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on subtext { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on muted { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on accent { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on accent2 { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }
    Behavior on accentFg { ColorAnimation { duration: t.fade; easing.type: Easing.OutCubic } }

    FileView {
        path: Quickshell.env("HOME") + "/.config/lumen/current-theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                t.last = j;
                t.name = j.name ?? t.name;
                if (!t.previewing) t.take(j);
            } catch (e) {
                console.warn("lumen: bad theme file", e);
            }
        }
    }
}
