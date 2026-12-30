import QtQuick
import Quickshell
import ".."

// The send button on a sticky note asks for this with the note's words
Scope {
    id: root
    property string text: ""
    Connections { target: Extras; function onAct(id, what) { if (id === "sharenote" && what.trim()) { root.text = what.slice(0, 2000); Extras.shut("sharenote"); Qt.callLater(() => Extras.open("sharenote")) } } }
    LazyLoader {
        active: Extras.windows.includes("sharenote")
        FriendPicker {
            id: win
            extra: "sharenote"; title: "Send this note"; knows: "react"; ready: root.text !== ""
            onPicked: f => Forum.send({ do: "to", id: f.id, text: root.text }, a => { if (win) win.took(f.id, a) })
            top: Component {
                Rectangle {
                    implicitHeight: Math.min(130, words.implicitHeight + 24); radius: Theme.r(6); color: "#f7d774"; clip: true
                    Label { id: words; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } wrapMode: Text.Wrap; textFormat: Text.PlainText; maximumLineCount: 6; elide: Text.ElideRight; text: root.text || "Press the send button on a sticky note"; color: "#2c2618" }
                }
            }
        }
    }
}
