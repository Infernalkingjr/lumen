import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."
import "../ClipRules.js" as Clip

// Hands over what you copied, only when it's asked for. What comes in is only shown, until Copy is pressed
Scope {
    id: root
    property string text: ""
    property var got: null               // the last one that came
    HotKey { extra: "friendclip"; name: "Hand over what I copied"; onDown: root.begin() }
    Connections { target: Extras; function onAct(id, what) { if (id !== "friendclip") return; if (what === "send") root.begin(); else if (what === "take") root.take(); else if (what === "report") { if (root.got) Forum.browse("/report?what=hand&id=" + root.got.id); else root.no("Nobody handed you anything") } } }
    function begin() { if (!read.running) read.running = true }
    function no(why) { Action.show("content_paste_off", why) }
    Process {
        id: read
        command: ["timeout", "3", "wl-paste", "--no-newline", "--type", "text"]
        stdout: StdioCollector { id: clip }
        onExited: {
            const t = clip.text, w = Hyprland.activeToplevel;
            if (!t.trim()) return root.no("No text on the clipboard");
            if (Clip.secret(t, w?.wayland?.appId ?? "", w?.title ?? "")) return root.no("That looks like a password or a code");
            if (t.length > 8000) return root.no("That's too long");
            root.text = t;
            const name = Extras.opt("friendclip", "friend").trim().toLowerCase(), f = name ? Forum.friends.find(f => f.name.toLowerCase() === name) : null;
            if (f) root.hand(f, a => Action.show(a.error ? "content_paste_off" : "content_paste_go", a.error ?? "Handed to " + f.name));
            else { Extras.shut("friendclip"); Qt.callLater(() => Extras.open("friendclip")) }
        }
    }
    function hand(f, then) { Forum.send({ do: "hand", id: f.id, kind: "clip", data: text }, then) }
    Handed { kind: "clip"; onCame: h => { root.got = h; Forum.tell({ key: "clip" + h.by, title: h.by + " handed you this", text: h.data.slice(0, 200), icon: "content_paste_go", image: Forum.faces[h.by] ?? "", button: "Copy", run: () => root.take() }) } }
    function take() { if (!got) return no("Nobody handed you anything"); if (!put.running) { put.stdinEnabled = true; put.running = true } }
    Process { id: put; command: ["wl-copy", "--type", "text/plain;charset=utf-8"]; stdinEnabled: true; onStarted: { write(root.got.data); stdinEnabled = false } onExited: code => Action.show(code ? "content_paste_off" : "content_paste", code ? "That didn't work" : "Copied") }
    LazyLoader {
        active: Extras.windows.includes("friendclip")
        FriendPicker {
            id: win
            extra: "friendclip"; title: "Hand over what you copied"; knows: "hand"; ready: root.text !== ""; button: "Hand over"; done: "Handed over"
            onPicked: f => root.hand(f, a => { if (win) win.took(f.id, a) })
            top: Component {
                Rectangle {
                    implicitHeight: Math.min(120, words.implicitHeight + 24); radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.07); clip: true
                    Label { id: words; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } wrapMode: Text.Wrap; textFormat: Text.PlainText; maximumLineCount: 5; elide: Text.ElideRight; text: root.text.slice(0, 600) || "Nothing yet" }
                }
            }
        }
    }
}
