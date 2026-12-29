import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Scope {
    id: d
    property var had: []
    property var offer: []
    property var queue: []
    property int failed: 0
    property int count: 0
    readonly property var files: Shelf.files
    Component.onCompleted: had = Shelf.files
    // the phone is only asked about once something was dropped
    onFilesChanged: {
        const fresh = files.filter(f => !had.includes(f));
        had = files;
        if (!fresh.length) return;
        offer = fresh; Phone.ready = false; Phone.check(); wait.restart();
    }
    Timer { id: wait; interval: 150; repeat: true; property int n: 0; onRunningChanged: n = 0; onTriggered: { if (Phone.ready) { stop(); d.ask() } else if (++n > 40) stop() } }
    function ask() {
        const l = offer; offer = [];
        if (!l.length || !Phone.known || !Phone.on || !Phone.phone.connected) return;
        Forum.tell({ key: "phonedrop", app: "Phone", title: l.length === 1 ? Shelf.name(l[0]) : l.length + " files", text: "Send to " + Phone.name + "?", icon: "send_to_mobile", button: "Send", run: () => d.send(l) });
    }
    function send(l) { queue = [...queue, ...l]; count += l.length; next() }
    function next() {
        if (sender.running) return;
        if (!queue.length) {
            if (count) Forum.tell({ key: "phonesent", app: "Phone", title: failed ? (failed === count ? "That didn't get to the phone" : failed + " of " + count + " didn't get to the phone") : count === 1 ? "Sent to the phone" : count + " files sent to the phone", icon: failed ? "error" : "check" });
            count = 0; failed = 0; return;
        }
        let path = ""; try { path = decodeURIComponent(queue[0].slice(7)) } catch (e) {}
        queue = queue.slice(1);
        if (!path.startsWith("/")) { failed++; next(); return }
        sender.command = ["timeout", "600", "phone-link", "send", "--to=" + Phone.name, path]; sender.running = true;
    }
    Process { id: sender; onExited: code => { if (code !== 0) d.failed++; Qt.callLater(d.next) } }
}
