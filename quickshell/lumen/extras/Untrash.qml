import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The last thing you deleted, back where it was. The first press says what, the second one does it
Scope {
    id: root
    property var last: null
    HotKey { extra: "untrash"; name: "Undo deleting a file"; onDown: root.press() }
    Connections { target: Extras; function onAct(id, what) { if (id === "untrash") root.press() } }
    function press() { if (last) put(); else if (!look.running && !back.running) look.running = true }
    function put() { if (back.running || !last) return; back.command = [LaunchMore.tool, "untrash", last.id]; last = null; gone.stop(); back.running = true }
    function drop() { last = null; gone.stop() }
    Timer { id: gone; interval: 12000; onTriggered: root.drop() }
    Process {
        id: look
        command: [LaunchMore.tool, "trashed"]
        stdout: StdioCollector { id: said }
        onExited: {
            let j = null; try { j = JSON.parse(said.text) } catch (e) {}
            if (!j?.id) { Action.show("restore_from_trash", j?.error ?? "That didn't work"); return }
            if (j.taken) { Action.show("restore_from_trash", "There's another " + j.name + " there now"); return }
            root.last = j; gone.restart();
            Notifs.note({ app: "Trash", key: "untrash", asks: true, icon: "restore_from_trash", title: "Put " + j.name + " back?", text: "In " + j.in + ". The key again does it too", seconds: 12, actions: [{ label: "Put it back", run: () => root.put() }, { label: "No", run: () => root.drop() }] });
        }
    }
    Process {
        id: back
        stdout: StdioCollector { id: out }
        onExited: { let j = null; try { j = JSON.parse(out.text) } catch (e) {} for (const n of Notifs.own.filter(n => n.key === "untrash")) n.dismiss(); Action.show(j?.ok ? "restore_from_trash" : "block", j?.ok ? j.path.split("/").pop() + " is back" : j?.error ?? "That didn't work") }
    }
}
