import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "IslandRules.js" as Rules

BarBit {
    readonly property var win: ToplevelManager.activeToplevel
    fixed: true; most: Extras.opt("wintitle", "wide")
    text: !win ? "" : Extras.opt("wintitle", "what") === "app" ? Rules.words(DesktopEntries.heuristicLookup(win.appId)?.name || win.appId, 60) : Rules.words(win.title, 200)
}
