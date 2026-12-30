import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import ".."

// Pictures from your chats, the newest first. They're looked for when a chat has something new, and only while the wallpaper can be seen
ColumnLayout {
    id: w
    readonly property string only: Extras.opt("photowall", "chat").trim().toLowerCase()
    readonly property var chats: Forum.knows("send") ? Forum.chats.filter(c => c.kind !== "all" && (!only || c.name.toLowerCase() === only)).slice(0, 6) : []
    readonly property string key: chats.map(c => c.id + ":" + c.rev + ":" + (c.message?.id ?? 0)).join()
    readonly property bool live: !Desktop.covered && !Sys.locked
    property string had: "-"
    property var photos: []              // { id, title, by, made, chat, path }
    property int asked: 0
    onKeyChanged: look()
    onLiveChanged: look()
    Component.onCompleted: look()
    function look() {
        if (!live || key === had) return;
        had = key;
        const n = ++asked, l = []; let left = chats.length;
        if (!left) { photos = []; return }
        for (const c of chats) Forum.send({ do: "photos", id: c.id }, a => {
            if (!w || n !== w.asked) return;
            for (const p of a.photos ?? []) l.push(Object.assign({ chat: c.id, path: w.photos.find(o => o.id === p.id)?.path ?? "" }, p));
            if (--left) return;
            w.photos = l.sort((a, b) => b.made - a.made || b.id - a.id).slice(0, 6);
            for (const p of w.photos.filter(p => !p.path)) Forum.send({ do: "media", id: p.id }, a => { if (w && a.path) w.photos = w.photos.map(o => o.id === p.id ? Object.assign({}, o, { path: a.path }) : o) });
        });
    }
    spacing: 9
    WidgetTitle { icon: "photo_library"; text: "Photos"; Layout.fillWidth: true }
    Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: !Forum.on ? "Connect the forum first, in Settings" : !Forum.knows("send") ? "The forum can't do this yet" : w.only && !w.chats.length ? "There's no chat with that name" : w.photos.length ? "" : "No pictures yet. Send one in a chat on the forum, under Add" }
    Grid {
        visible: w.photos.length > 0; columns: 2; spacing: 10; Layout.alignment: Qt.AlignHCenter
        Repeater {
            model: w.photos
            Rectangle {
                id: p
                required property var modelData
                required property int index
                width: 120; height: 128; color: "#f6f4ee"; rotation: over.hovered ? 0 : [-2.2, 1.6, 1.2, -1.4, -0.8, 2][index]; antialiasing: true
                Behavior on rotation { NumberAnimation { duration: Theme.ms(160) } }
                layer.enabled: true; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.35; shadowBlur: 0.5; shadowVerticalOffset: 3 }
                Rectangle { x: 7; y: 7; width: 106; height: 96; color: "#d9d5ca"; clip: true; Image { anchors.fill: parent; source: p.modelData.path ? "file://" + p.modelData.path : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 320 } }
                Text { x: 8; width: 104; y: 108; text: p.modelData.title || p.modelData.by; textFormat: Text.PlainText; elide: Text.ElideRight; color: "#3b3730"; font.family: Theme.font; font.pixelSize: 11 }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { Forum.show("chat", p.modelData.chat); Lumen.panel = "forum" } }
            }
        }
    }
}
