pragma Singleton
import QtQuick
import Quickshell

// What other programs may read and change: `lumen get` and `lumen set`, see docs/API.md.
Singleton {
    id: root
    function read() {
        return {
            dnd: Lumen.dnd, island: !Lumen.islandHidden, awake: Sys.caffeine, game: Game.on, lowpower: LowPower.on,
            widgets: { on: Desktop.on, list: Desktop.all.map(w => Object.assign({ id: w.id, name: w.name, about: w.about, on: Desktop.isOn(w.id), look: w.app ? "card" : Desktop.look(w.id) }, w.app ? { app: w.app } : {})) },
            apps: Apps.list.map(a => ({ id: a.id, name: a.name, about: a.about, on: !Apps.isOff(a.id) }))
        };
    }
    // Answers "ok true", "ok false" or "error: why".
    function change(key, id, value) {
        if (key === "places") {
            if (value !== "reset") return "error: places can only be reset";
            if (!Desktop.loaded) return "error: still starting, try again";
            Desktop.resetPlaces();
            return "ok true";
        }
        if (key === "look") {
            if (!Desktop.looks.some(l => l.id === value)) return "error: looks are " + Desktop.looks.map(l => l.id).join(", ");
            if (!Desktop.loaded) return "error: still starting, try again";
            if (id === "all") Desktop.setLooks(value);
            else if (Desktop.builtin.some(w => w.id === id)) Desktop.setLook(id, value);
            else return "error: no widget with looks called " + id;
            return "ok " + value;
        }
        if (!["on", "off", "toggle"].includes(value)) return "error: use on, off or toggle";
        const pick = now => value === "toggle" ? !now : value === "on";
        let v;
        switch (key) {
        case "dnd": v = pick(Lumen.dnd); Lumen.dnd = v; break;
        case "island": v = pick(!Lumen.islandHidden); Lumen.islandHidden = !v; break;
        case "awake": v = pick(Sys.caffeine); Sys.setCaffeine(v); break;
        case "widgets": case "widget": case "app":
            if (!Desktop.loaded) return "error: still starting, try again";
            if (key === "widgets") { v = pick(Desktop.on); if (v !== Desktop.on) Desktop.toggleAll() }
            else if (key === "widget") {
                if (!Desktop.all.some(w => w.id === id)) return "error: no widget called " + id;
                v = pick(Desktop.isOn(id)); Desktop.setOn(id, v);
            } else {
                if (!Apps.list.some(a => a.id === id)) return "error: no connected app called " + id;
                v = pick(!Apps.isOff(id)); Desktop.setApp(id, v);
            }
            break;
        default: return "error: no setting called " + key;
        }
        return "ok " + v;
    }
}
