pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "PrefRules.js" as Rules

// What Studio → Settings changes, kept in ~/.config/lumen/settings.json. Only what differs from the start is saved.
Singleton {
    id: root
    property var saved: ({})
    property bool loaded: false
    readonly property var all: Rules.all(saved)

    readonly property bool animations: all.animations
    readonly property string motion: all.motion
    readonly property real textSize: all.textSize
    readonly property real opacity: Extras.on("contrast") || Extras.on("win98") || Theme.style ? 1 : Extras.on("glassy") ? Math.min(0.58, all.opacity) : all.opacity
    readonly property bool clock12: all.clock12
    readonly property bool date: all.date
    readonly property bool workspaces: all.workspaces
    readonly property bool music: all.music
    readonly property bool network: all.network
    readonly property bool battery: all.battery
    readonly property bool percent: all.percent
    readonly property int popup: all.popup
    readonly property int low: all.low
    readonly property int last: all.last
    readonly property int saveAt: all.saveAt
    readonly property string scrollPad: all.scrollPad
    readonly property string scrollMouse: all.scrollMouse
    readonly property bool checkUpdates: all.checkUpdates
    readonly property bool autoTheme: all.autoTheme
    readonly property string dayTheme: all.dayTheme
    readonly property string nightTheme: all.nightTheme
    readonly property int dayAt: all.dayAt
    readonly property int nightAt: all.nightAt
    readonly property bool original: all.original
    readonly property string place: all.place
    readonly property string side: all.side
    readonly property bool attach: Theme.wears.attach ?? all.attach
    readonly property string corners: Extras.on("win98") ? "square" : Theme.wears.corners ?? all.corners
    readonly property int barSize: all.barSize
    readonly property string barWidth: all.barWidth
    readonly property string ink: all.ink
    readonly property bool edge: all.edge && !Theme.style
    readonly property string info: all.info
    readonly property string spaces: all.spaces
    readonly property bool seconds: all.seconds
    readonly property bool day: all.day
    readonly property bool layout: all.layout
    readonly property var pieces: all.pieces
    readonly property bool built: pieces.length > 0
    readonly property string barFont: all.barFont
    readonly property string font: all.font
    readonly property string bigFont: all.bigFont
    readonly property bool switcher: all.switcher
    readonly property bool draw: all.draw
    readonly property bool forumNotes: all.forumNotes
    readonly property bool forumWall: all.forumWall
    readonly property string actionKey: all.actionKey
    readonly property string actionTap: all.actionTap
    readonly property string actionHold: all.actionHold
    readonly property bool dock: all.dock
    readonly property bool dockHide: all.dockHide
    readonly property int dockSize: all.dockSize
    readonly property var dockPins: all.dockPins
    readonly property var startHidden: all.startHidden
    readonly property var styles: Rules.STYLES
    readonly property string style: Rules.styleOf(saved)
    readonly property bool changed: Object.keys(saved).length > 0

    function set(key, value) {
        if (!loaded) return;
        saved = Rules.changed(saved, key, value);
        save.restart();
    }
    function setStyle(id) { if (loaded) { saved = Rules.restyle(saved, id); save.restart() } }
    // a scene sets these together: what it doesn't say is as at the start. The rest stays
    function replace(keys, to) { if (!loaded) return; const s = Object.assign({}, saved); for (const k of keys) delete s[k]; saved = Rules.clean(Object.assign(s, to)); save.restart() }
    function restore(all) { if (loaded) { saved = Rules.clean(all); save.restart() } }
    function flip(key, app) { set(key, Rules.flip(all[key], app)) }     // an app in or out of a list
    function reset() { if (loaded) { saved = {}; save.restart() } }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/settings.json"
        printErrors: false
        watchChanges: true
        blockLoading: true               // the island starts out right instead of changing a moment later
        onFileChanged: reload()
        onLoadFailed: root.loaded = true // no file yet
        onLoaded: {
            try { root.saved = Rules.clean(JSON.parse(text())) } catch (e) { console.warn("lumen: bad settings.json", e) }
            root.loaded = true;
        }
    }
    Timer { id: save; interval: 300; onTriggered: file.setText(JSON.stringify(root.saved, null, 2) + "\n") }
}
