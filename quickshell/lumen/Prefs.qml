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
    readonly property real textSize: all.textSize
    readonly property real opacity: all.opacity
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
    readonly property bool checkUpdates: all.checkUpdates
    readonly property bool autoTheme: all.autoTheme
    readonly property string dayTheme: all.dayTheme
    readonly property string nightTheme: all.nightTheme
    readonly property int dayAt: all.dayAt
    readonly property int nightAt: all.nightAt
    readonly property bool changed: Object.keys(saved).length > 0

    function set(key, value) {
        if (!loaded) return;
        saved = Rules.changed(saved, key, value);
        save.restart();
    }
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
