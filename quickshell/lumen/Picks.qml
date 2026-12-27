pragma Singleton
import QtQuick
import Quickshell

// The apps in the shortcuts widget.
Singleton {
    readonly property int most: 9
    readonly property var apps: Desktop.shortcuts.map(id => DesktopEntries.applications.values.find(e => e.id === id)).filter(e => e)
    function icon(e) { return Quickshell.iconPath(e.icon, "application-x-executable") }
    function run(e) { if (e.runInTerminal) Quickshell.execDetached(["foot", "-e"].concat(e.command)); else e.execute() }
    function has(id) { return Desktop.shortcuts.includes(id) }
    function toggle(id) { Desktop.setShortcuts(has(id) ? Desktop.shortcuts.filter(x => x !== id) : [...Desktop.shortcuts, id].slice(0, most)) }
    function find(q) {
        q = q.toLowerCase();
        return DesktopEntries.applications.values.filter(e => !e.noDisplay && (q ? e.name.toLowerCase().includes(q) : has(e.id))).sort((a, b) => a.name.localeCompare(b.name)).slice(0, 12);
    }
}
