pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Where a city is and what time it is there, for the night sky and the world clocks. First from the list of time zones on this
// computer. A city that isn't in it is looked up at Open-Meteo by its name (no account), and remembered in ~/.cache/lumen/places.json.
Singleton {
    id: root
    property var known: ({})         // "seoul" → { name, lat, lon, zone }, or null when nobody knows it
    property var found: ({})         // the ones that were looked up
    property var shifts: ({})        // zone → minutes from UTC
    property var queue: []
    property string here: ""         // this computer's own zone

    function key(s) { return s.trim().toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/\s+/g, " ") }
    // undefined: not known yet, and being looked for. null: there's no such place
    function get(text) {
        const m = /^\s*(-?\d{1,2}(?:\.\d+)?)\s*[, ]\s*(-?\d{1,3}(?:\.\d+)?)\s*$/.exec(text), k = key(text);
        if (m) return Math.abs(m[1]) <= 90 && Math.abs(m[2]) <= 180 ? { name: text.trim(), lat: Number(m[1]), lon: Number(m[2]), zone: "" } : null;
        if (!k) { const z = Object.values(known).find(p => p.zone === here); return z ?? null }
        return known[k] ?? found[k];
    }
    // call it when somebody is done typing
    function look(text) { const k = key(text); if (k.length < 2 || get(text) !== undefined || queue.includes(k)) return; queue = [...queue, k]; next() }
    function next() {
        if (asker.running || !queue.length) return;
        asker.command = ["curl", "-sSfm", "15", "-G", "https://geocoding-api.open-meteo.com/v1/search", "--data-urlencode", "name=" + queue[0], "-d", "count=1&language=en&format=json"];
        asker.running = true;
    }
    Process {
        id: asker
        stdout: StdioCollector { id: said }
        onExited: code => {
            const k = root.queue[0]; root.queue = root.queue.slice(1);
            if (code === 0) try {
                const r = JSON.parse(said.text).results?.[0];
                root.found = Object.assign({}, root.found, { [k]: r ? { name: String(r.name), lat: Number(r.latitude), lon: Number(r.longitude), zone: /^[A-Za-z0-9_+\/-]+$/.test(r.timezone ?? "") ? r.timezone : "" } : null });
                if (r) memory.setText(JSON.stringify(root.found) + "\n");
            } catch (e) {}
            Qt.callLater(root.next);
        }
    }
    // minutes from UTC in each of these zones. Summer time changes them, so ask again every hour
    function askShifts(zones) {
        const l = [...new Set(zones)].filter(z => z); if (!l.length || dates.running) return;
        dates.zones = l; dates.command = ["sh", "-c", "for z; do TZ=\"$z\" date +%z; done", "sh"].concat(l); dates.running = true;
    }
    Process {
        id: dates
        property var zones: []
        stdout: StdioCollector { onStreamFinished: {
            const s = Object.assign({}, root.shifts);
            text.trim().split("\n").forEach((l, i) => { const m = /^([+-])(\d\d)(\d\d)$/.exec(l); if (m) s[dates.zones[i]] = (m[1] === "-" ? -1 : 1) * (Number(m[2]) * 60 + Number(m[3])) });
            root.shifts = s;
        } }
    }
    FileView { id: memory; path: Lumen.home + "/.cache/lumen/places.json"; printErrors: false; blockLoading: true; onLoaded: try { root.found = JSON.parse(text()) ?? {} } catch (e) {} }
    FileView {
        path: "/usr/share/zoneinfo/zone.tab"; printErrors: false; blockLoading: true
        onLoaded: {
            const out = {};
            const deg = s => { const n = s.replace(/^[+-]/, ""), d = n.length > 5 ? n.slice(0, -4) : n.slice(0, -2), r = n.slice(d.length); return (s[0] === "-" ? -1 : 1) * (Number(d) + Number(r.slice(0, 2)) / 60 + Number(r.slice(2) || 0) / 3600) };
            for (const l of text().split("\n")) {
                const [, at, zone] = l.split("\t"), m = /^([+-]\d+)([+-]\d+)$/.exec(at ?? ""); if (!m || l[0] === "#") continue;
                const name = zone.split("/").pop().replace(/_/g, " "); out[root.key(name)] = { name: name, lat: deg(m[1]), lon: deg(m[2]), zone: zone };
            }
            root.known = out;
        }
    }
    Process { running: true; command: ["sh", "-c", "readlink -f /etc/localtime"]; stdout: StdioCollector { onStreamFinished: root.here = text.trim().replace(/^.*zoneinfo\/(posix\/)?/, "") } }
}
