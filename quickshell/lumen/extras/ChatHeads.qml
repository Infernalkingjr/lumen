import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// A face for each chat with something new. A click opens it, a right click puts it away until there's more
Scope {
    id: root
    property var away: ({})              // chat → the message it was put away at
    readonly property var list: !Forum.on || Zen.chatsOff || Sys.locked ? [] : Forum.chats.filter(c => c.kind !== "all" && c.fresh > 0 && c.message && (away[c.id] ?? 0) < c.message.id && !(Forum.seen && Forum.at?.what === "chat" && Forum.at.id === c.id)).slice(0, 5)
    property bool left: false
    property real at: 0.35               // how far down, as a part of the screen
    Kept { id: file; name: "chat-heads"; onRead: j => { const v = JSON.parse(j); if (typeof v?.at === "number") root.at = Math.max(0, Math.min(1, v.at)); root.left = v?.left === true } }
    LazyLoader {
        active: root.list.length > 0
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"; exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "lumen-heads"
            mask: Region { item: heads.down ? all : heads }        // all of it while a face is held, or the moves stop at its edge
            Item { id: all; anchors.fill: parent }
            Column {
                id: heads
                property bool held: false
                property bool down: false
                property real dx: 0
                spacing: 10
                x: held ? dx : root.left ? 14 : win.width - width - 14
                y: Math.max(60, Math.min(win.height - height - 20, root.at * win.height))
                Behavior on x { enabled: !heads.held; NumberAnimation { duration: Theme.ms(220); easing.type: Easing.OutCubic } }
                Repeater {
                    model: root.list.length         // not the list: news in the middle of a drag would make them all again
                    Item {
                        id: h
                        required property int index
                        property var modelData: ({})
                        Component.onCompleted: modelData = root.list[index]
                        Connections { target: root; function onListChanged() { if (root.list[h.index]) h.modelData = root.list[h.index] } }
                        width: 52; height: 52
                        Rectangle { anchors { fill: parent; margins: -3 } radius: Theme.r(29); color: Theme.ground; border.width: 2; border.color: Theme.accent }
                        ForumFace { anchors.fill: parent; size: 52; name: h.modelData.name ?? ""; symbol: h.modelData.kind === "dm" ? "" : "group" }
                        Rectangle {
                            anchors { right: parent.right; top: parent.top; margins: -5 } height: 20; width: Math.max(20, n.implicitWidth + 11); radius: 10; color: Theme.accent
                            Label { id: n; anchors.centerIn: parent; text: h.modelData.fresh ?? ""; color: Theme.accentFg; font.pixelSize: Theme.px(11); font.weight: Font.Bold }
                        }
                        Rectangle {
                            visible: ma.containsMouse && !heads.held
                            anchors.verticalCenter: parent.verticalCenter; x: root.left ? parent.width + 12 : -width - 12
                            width: Math.min(280, Math.max(who.implicitWidth, what.implicitWidth) + 26); height: words.implicitHeight + 18; radius: Theme.r(16); color: Theme.ground
                            Column {
                                id: words
                                x: 13; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 26
                                Label { id: who; width: parent.width; text: h.modelData.kind === "dm" ? h.modelData.name : (h.modelData.message?.by ?? "") + " in " + h.modelData.name ?? ""; font.weight: Font.Bold; font.pixelSize: Theme.px(12) }
                                Label { id: what; width: parent.width; text: h.modelData.message?.text ?? ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                            }
                        }
                        MouseArea {
                            id: ma
                            property point from
                            property bool moved: false
                            anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; preventStealing: true
                            onPressed: e => { from = mapToItem(heads, e.x, e.y); moved = false; heads.down = e.button === Qt.LeftButton }
                            onPositionChanged: e => {
                                if (!(pressedButtons & Qt.LeftButton)) return;
                                const p = mapToItem(null, e.x, e.y), x = p.x - from.x, y = p.y - from.y;
                                if (!moved && Math.abs(x - heads.x) + Math.abs(y - heads.y) < 8) return;
                                moved = true; heads.dx = x; heads.held = true; root.at = Math.max(0, y) / win.height;
                            }
                            onReleased: {
                                heads.down = false;
                                if (moved) { root.left = heads.dx + heads.width / 2 < win.width / 2; heads.held = false; file.keep({ left: root.left, at: root.at }) } }
                            onCanceled: heads.held = heads.down = false
                            onClicked: e => {
                                if (moved) return;
                                if (e.button === Qt.RightButton) root.away = Object.assign({}, root.away, { [h.modelData.id]: h.modelData.message.id });
                                else { Forum.show("chat", h.modelData.id); if (Forum.windowOpen) Forum.raise(); else Lumen.panel = "forum" }
                            }
                        }
                    }
                }
            }
        }
    }
}
