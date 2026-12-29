pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "extras/IslandRules.js" as Rules

// The timetable that's typed in once (extras/Timetable.qml), in ~/.config/lumen/timetable.json, and which class it is now
Singleton {
    id: root
    property var list: []
    property bool loaded: false
    readonly property date time: clock.date
    readonly property int day: time.getDay() || 7            // Monday is 1
    readonly property int minute: time.getHours() * 60 + time.getMinutes()
    readonly property var at: Rules.classes(list, day, minute)
    readonly property bool inClass: at.now !== null
    function save(l) { list = Rules.table(l); if (loaded) file.setText(JSON.stringify(list, null, 1) + "\n") }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/lumen/timetable.json"
        printErrors: false; watchChanges: true; blockLoading: true
        onFileChanged: reload()
        onLoadFailed: { root.list = []; root.loaded = true }
        onLoaded: { try { root.list = Rules.table(JSON.parse(text())) } catch (e) { console.warn("lumen: bad timetable.json", e) } root.loaded = true }
    }
}
