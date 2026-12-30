pragma Singleton
import QtQuick
import Quickshell

// Small answers for the island's extras
Singleton {
    // another island on the other screens: its pieces. "none" only shows up when it has something to say
    readonly property var others: ({ clock: ["clock"], spaces: ["workspaces", "clock"], song: ["clock", "cover", "title"], none: ["clock"] })
    // the screen with the whole island: the one that's named, or the first
    readonly property string main: { const n = Extras.opt("perscreen", "main").trim().toLowerCase(), s = Quickshell.screens; return ((n && s.find(s => s.name.toLowerCase() === n)) || s[0])?.name ?? "" }
    function isMain(screen) { return screen?.name === main }
}
