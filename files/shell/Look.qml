pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lumen's colours, live. Every place at the top of the map gets one of the theme's colours, and what's inside keeps it.
Singleton {
    id: t
    property color bg: "#1a1b26"
    property color surface: "#24283b"
    property color surface2: "#2f3549"
    property color text: "#c0caf5"
    property color subtext: "#a9b1d6"
    property color muted: "#565f89"
    property color accent: "#7aa2f7"
    property color accentFg: "#111111"
    property bool dark: true
    property var hues: ["#7aa2f7", "#bb9af7", "#9ece6a", "#e0af68", "#7dcfff", "#f7768e"]
    readonly property string font: "Inter"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string icons: "Material Symbols Rounded"
    signal changed()

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function mix(a, b, f) { return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, 1) }

    FileView {
        path: Quickshell.env("HOME") + "/.config/lumen/current-theme.json"
        watchChanges: true; blockLoading: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                for (const k of ["bg", "surface", "surface2", "text", "subtext", "muted", "accent"]) if (j[k]) t[k] = j[k];
                t.accentFg = j.onAccent ?? "#111111"; t.dark = j.dark ?? true;
                t.hues = ["accent", "accent2", "green", "yellow", "cyan", "red", "blue", "magenta"].map(k => j[k]).filter((c, i, a) => c && a.indexOf(c) === i);
                t.changed();
            } catch (e) { console.warn("map: bad theme file", e) }
        }
    }
}
