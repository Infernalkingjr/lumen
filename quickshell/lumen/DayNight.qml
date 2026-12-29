pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "PrefRules.js" as Rules

// One theme for the day and one for the night. It only acts when one turns into the other (or a choice changes),
// so a theme picked by hand in between stays until then.
Singleton {
    id: root
    property bool ready: false
    property string last: ""         // day | night, what was set last. "" while it's off
    readonly property string now: Rules.period(clock.date.getHours(), Prefs.dayAt, Prefs.nightAt)
    readonly property bool can: ready && Prefs.loaded && Lumen.themes.length > 0

    // several choices can change together, so it waits until they all have
    function look() { looking.restart() }
    function chosen(which) { if (can && Prefs.autoTheme && now === which) { again = true; look() } }
    property bool again: false
    Timer { id: looking; interval: 50; onTriggered: root.really() }
    function really() {
        if (!can) return;
        const want = Prefs.autoTheme ? now : "";
        if (want === last && !again) return;
        again = false; last = want; file.setText(want + "\n");
        if (want) use(want);
    }
    function use(which) {
        const id = which === "day" ? Prefs.dayTheme : Prefs.nightTheme;
        if (id !== Lumen.themeId && Lumen.themes.some(t => t.id === id)) Lumen.setTheme(id);
    }
    // the first time, it starts from what's there
    function toggle() {
        if (!Prefs.autoTheme && Prefs.saved.dayTheme === undefined && Prefs.saved.nightTheme === undefined && Lumen.themes.some(t => t.id === Lumen.themeId))
            Prefs.set(Theme.dark ? "nightTheme" : "dayTheme", Lumen.themeId);
        Prefs.set("autoTheme", !Prefs.autoTheme);
    }
    onNowChanged: look()
    onCanChanged: look()
    Connections {
        target: Prefs
        function onAutoThemeChanged() { root.look() }
        function onDayThemeChanged() { root.chosen("day") }
        function onNightThemeChanged() { root.chosen("night") }
        // hyprlock's clock is written into its settings
        function onClock12Changed() { if (Prefs.loaded) relock.restart() }
    }
    // and so are the sizes for every screen
    Connections { target: Quickshell; function onScreensChanged() { if (Lumen.lockId === "clock") relock.restart() } }
    // and what the lock screen shows more of (extras/LockScreen.qml)
    readonly property string onLock: Extras.on("lockscreen") ? JSON.stringify(Extras.saved.lockscreen) : ""
    onOnLockChanged: relock.restart()
    Timer { id: relock; interval: 800; onTriggered: Lumen.lumen(["lock", "refresh"]) }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/lumen/daynight"
        printErrors: false
        onLoaded: { if (!root.ready) { const t = text().trim(); root.last = t === "day" || t === "night" ? t : ""; root.ready = true } }
        onLoadFailed: root.ready = true
    }
}
