import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// USB sticks on the island: how full, open, eject. udev says when one comes or goes, so nothing is asked in between.
Scope {
    id: root
    property var list: []
    property string busy: ""
    readonly property string tool: Lumen.home + "/.local/bin/lumen-sys"
    Component.onDestruction: { for (const s of list) Apps.hide("usb" + s.disk) }
    function size(n) { return n >= 1e12 ? (n / 1e12).toFixed(1) + " TB" : n >= 1e9 ? (n / 1e9).toFixed(n < 1e10 ? 1 : 0) + " GB" : Math.round(n / 1e6) + " MB" }
    function show(s) {
        Apps.show("usb" + s.disk, { title: s.name, text: busy === s.disk ? "Ejecting. Leave it in" : s.whole ? size(s.whole - s.used) + " free of " + size(s.whole) : size(s.size) + (s.can ? ", not opened yet" : ", nothing on it this computer can read"),
                                    icon: "usb", progress: s.whole ? s.used / s.whole : -1, seconds: 86400, actions: busy === s.disk ? [] : [...(s.can ? [{ id: "open", label: "Open" }] : []), { id: "eject", label: "Eject" }] }, a => root.press(s, a));
    }
    function press(s, a) { if (act.running) return; if (a === "eject") { busy = s.disk; show(s) } act.stick = s; act.what = a; act.command = [tool, a, s.disk]; act.running = true }
    Process {
        id: act
        property var stick
        property string what
        stdout: StdioCollector { id: said }
        onExited: {
            let j = null; try { j = JSON.parse(said.text) } catch (e) {}
            root.busy = "";
            if (j?.mount) { Quickshell.execDetached(["xdg-open", j.mount]); soon.restart() }
            else if (j?.ok) { root.done = [...root.done, stick.disk]; Apps.hide("usb" + stick.disk); Action.show("eject", j.say); soon.restart() }
            else { root.show(stick); Apps.show("usbno", { title: stick.name, text: j?.error ?? "That didn't work", icon: "usb", tone: "yellow", seconds: 10, actions: [{ id: "ok", label: "OK" }] }, () => Apps.hide("usbno")) }
        }
    }
    property var done: []            // ejected, but still in: some can't be turned off
    Process {
        id: look
        running: true
        command: [root.tool, "sticks"]
        stdout: StdioCollector { id: found }
        onExited: {
            let l; try { l = JSON.parse(found.text).list ?? [] } catch (e) { return }
            root.done = root.done.filter(d => l.some(s => s.disk === d)); const all = l; l = l.filter(s => !root.done.includes(s.disk));
            for (const s of root.list) if (!l.some(n => n.disk === s.disk)) Apps.hide("usb" + s.disk);
            root.list = l; for (const s of l) root.show(s);
        }
    }
    Timer { id: soon; interval: 900; onTriggered: if (look.running) restart(); else look.running = true }
    // how full it is changes too, but nobody looks at that all the time
    Timer { interval: 60000; repeat: true; running: root.list.some(s => s.mount) && !LowPower.on; onTriggered: soon.restart() }
    Process { running: true; command: ["udevadm", "monitor", "--udev", "--subsystem-match=block"]; stdout: SplitParser { onRead: line => { if (/ (add|remove|change) /.test(line)) { if (/ remove /.test(line)) root.done = []; soon.restart() } } } }
}
