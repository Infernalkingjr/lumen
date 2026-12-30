import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// A bell when a class from the timetable is over, and when one starts if you want that too
Scope {
    id: root
    readonly property int minute: Classes.minute
    property int day: Classes.day
    property int last: Classes.minute
    onMinuteChanged: {
        const from = last, now = minute, same = day === Classes.day; last = now; day = Classes.day;
        if (!same || now - from !== 1 || Game.on || Sys.micUsers.length) return;       // it slept, or somebody would hear it
        const l = Classes.list.filter(c => c.day === day);
        if (l.some(c => c.end === now) || Extras.opt("bell", "start") && l.some(c => c.start === now)) ring();
    }
    function ring() { if (!play.running) play.running = true }
    Connections { target: Extras; function onAct(id) { if (id === "bell") root.ring() } }
    readonly property string sounds: "/usr/share/sounds/freedesktop/stereo/"
    Process { id: play; command: ["pw-play", "--volume", String(Extras.opt("bell", "loud")), root.sounds + Extras.opt("bell", "sound") + ".oga"]; onExited: code => { if (code) School.tell({ key: "bell", app: "Bell", icon: "notifications", title: "The bell can't be played", text: "Its sounds are in the package sound-theme-freedesktop" }) } }
}
