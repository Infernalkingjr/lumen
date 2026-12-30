import QtQuick
import Quickshell
import ".."
import "ToolRules.js" as Rules

// Before you leave: only when there's something to know about the weather. It asks for it once, then
Scope {
    id: root
    readonly property int at: Rules.clock(Extras.opt("leave", "time"))
    readonly property int minute: clock.date.getHours() * 60 + clock.date.getMinutes()
    readonly property bool due: at >= 0 && minute >= at - Extras.opt("leave", "before") && minute < at && Rules.onDay(Extras.opt("leave", "days"), clock.date.getDay())
    property string asked: ""        // the day it asked for
    property bool waiting: false
    onDueChanged: look()
    Component.onCompleted: look()
    function look() { const d = Qt.formatDate(clock.date, "yyyy-MM-dd"); if (!due || asked === d || !Weather.town) return; asked = d; waiting = true; Weather.now = null; Weather.check(true, true); say() }
    Connections { target: Weather; function onNowChanged() { root.say() } }
    function say() {
        if (!waiting || !Weather.now) return; waiting = false;
        const d = Weather.days.find(d => d.day === root.asked), t = Rules.leaving(d);
        if (t) Notifs.note({ app: "Weather", key: "leave", icon: Weather.icon(d.sky, false), title: t, text: "You leave at " + Theme.time(new Date(2000, 0, 1, Math.floor(at / 60), at % 60)) + (/rain|storm|snow/i.test(t) ? ". Take something for it" : ""), seconds: 30 });
    }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: root.look() }
}
