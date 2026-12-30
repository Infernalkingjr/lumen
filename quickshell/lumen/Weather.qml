pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The forecast for the town typed into the weather widget, through Pigeon's weather
// connector (Open-Meteo, no account). Asks for nothing until there is a town.
Singleton {
    id: w
    readonly property string town: Desktop.town
    property string place: ""
    property var now: null        // { sky, temperature, feels_like, wind }
    property var days: []         // [{ day, sky, high, low, rain }]
    property string problem: ""
    property real checked: 0
    readonly property bool ready: now !== null
    readonly property string temp: ready ? deg(now.temperature) : ""
    readonly property string sky: ready ? cap(now.sky) : ""
    readonly property bool night: { const h = clock.date.getHours(); return h < 6 || h >= 19 }

    readonly property bool onBar: Prefs.pieces.includes("weather") && !Lumen.islandHidden
    onOnBarChanged: check()
    readonly property bool onLock: Extras.on("lockscreen") && Extras.opt("lockscreen", "weather")
    onOnLockChanged: check()

    function deg(n) { return Math.round(n) + "°" }
    function cap(s) { return s ? s[0].toUpperCase() + s.slice(1) : "" }
    function icon(sky, dark) {
        if (/thunder/.test(sky)) return "thunderstorm";
        if (/snow/.test(sky)) return "weather_snowy";
        if (/rain|drizzle|shower/.test(sky)) return "rainy";
        if (/fog/.test(sky)) return "foggy";
        if (/partly/.test(sky)) return dark ? "partly_cloudy_night" : "partly_cloudy_day";
        if (/cloud/.test(sky)) return "cloud";
        return dark ? "clear_night" : "clear_day";
    }
    function tone(sky) { return /clear/.test(sky) ? Theme.yellow : /rain|drizzle|shower|thunder/.test(sky) ? Theme.blue : /snow/.test(sky) ? Theme.cyan : Theme.text }
    function range(i) { return days[i] ? "High " + deg(days[i].high) + "  Low " + deg(days[i].low) : "" }
    function dayName(i, long) { return i === 0 && long ? "Today" : Qt.formatDate(new Date(days[i].day + "T12:00"), long ? "dddd" : "ddd") }

    Process {
        id: proc
        property string asked
        stdout: StdioCollector { id: out }
        onExited: code => {
            if (asked !== w.town) { w.check(true); return }
            try {
                if (code !== 0) throw new Error("exit " + code);
                const j = JSON.parse(out.text), d = j.result ?? j;
                w.now = d.now; w.days = d.days; w.place = d.place.split(",")[0]; w.problem = "";
                if (Desktop.newTown) { Desktop.newTown = false; Desktop.looked("weather") }
            } catch (e) { w.problem = "Couldn't get the weather for " + asked }
        }
    }
    function check(force, asked) {
        if (!town || proc.running || !(asked || onBar || onLock || Extras.on("skyfall") || Extras.windows.includes("morning") || (!Desktop.covered && Desktop.on && Desktop.isOn("weather")))) return;
        if (!force && Date.now() - checked < 29.5 * 60000) return;
        checked = Date.now(); proc.asked = town;
        proc.command = ["timeout", "40", "pigeon", "connect", "run", "weather", "forecast", "place=" + town, "days=7", "--json"];
        proc.running = true;
    }
    onTownChanged: { now = null; days = []; problem = ""; check(true) }
    Connections { target: Desktop; function onCoveredChanged() { w.check() } function onPlacesChanged() { w.check() } }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: w.check() }
    Component.onCompleted: check()
}
