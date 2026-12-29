import QtQuick
import Quickshell
import Quickshell.Io

// Runs a command for a widget every so many minutes, only while that widget is on
// and the wallpaper can be seen.
Scope {
    id: p
    property string wid
    property real every: 30          // minutes
    property var command
    property bool wanted: false      // something else shows it too, whatever the wallpaper does
    property bool resting: false     // nobody can see it for another reason
    property real checked: 0
    signal got(string text)
    signal failed()
    function check(force) {
        if (!Desktop.loaded || !wanted && (Desktop.covered || !Desktop.on || !Desktop.isOn(wid) || resting) || proc.running) return;
        if (!force && Date.now() - checked < (every - 0.1) * 60000) return;
        checked = Date.now(); proc.command = command; proc.running = true;
    }
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => {
            if (code === 0) { p.got(out.text); return }
            p.checked = Date.now() - Math.max(0, p.every - 5) * 60000;   // no internet yet, say: try again in 5 minutes
            p.failed();
        }
    }
    onRestingChanged: check()
    onWantedChanged: check()
    Connections { target: Desktop; function onCoveredChanged() { p.check() } function onPlacesChanged() { p.check() } function onOnChanged() { p.check() } }
    SystemClock { precision: SystemClock.Minutes; onDateChanged: p.check() }
    Component.onCompleted: check()
}
