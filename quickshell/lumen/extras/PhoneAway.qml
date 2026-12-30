import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import ".."

// Locks when the phone you picked was connected and isn't any more. It knows nothing else about the phone, and coming back does nothing
Scope {
    id: root
    property var phone: null         // { a: address, n: name }
    Own { id: file; name: "lock-phone"; onRead: t => { const j = JSON.parse(t); if (/^[0-9A-F:]{17}$/i.test(j?.a ?? "") && typeof j.n === "string") root.phone = { a: j.a, n: j.n.slice(0, 60) } } }
    function pick(p) { phone = p; file.keep(p ?? ({})); here = false; near = false; Qt.callLater(look) }
    readonly property var hub: Bluetooth.defaultAdapter
    readonly property var device: phone ? Bluetooth.devices.values.find(d => d.address === phone.a) ?? null : null
    readonly property bool now: device?.connected ?? false
    property bool near: false        // it was here
    property bool here: false
    onNowChanged: look()
    Component.onCompleted: look()
    function look() {
        if (now) { near = true; away.stop(); note?.dismiss(); note = null }
        else if (near) {
            near = false;
            if (Sys.locked || !hub?.enabled || woke) return;           // Bluetooth went off here, or it slept: nobody walked away
            asked = Date.now(); away.restart(); const n = Extras.opt("phoneaway", "after");
            note = Notifs.note({ key: "phoneaway", icon: "phonelink_lock", title: phone.n + " is gone", text: "It locks in " + (n < 60 ? n + " seconds" : n === 60 ? "a minute" : n / 60 + " minutes"), seconds: n, actions: [{ label: "Stay open", run: () => away.stop() }] });
        }
    }
    property var note: null
    property real asked: 0
    Timer { id: away; interval: Extras.opt("phoneaway", "after") * 1000; onTriggered: { root.note?.dismiss(); root.note = null; if (!root.now && root.hub?.enabled && !Sys.locked && Date.now() - root.asked < interval + 8000) Lumen.lock() } }
    // after sleep every connection is gone at first
    property bool woke: false
    property real beat: Date.now()
    Timer { interval: 5000; repeat: true; running: root.phone !== null; onTriggered: { if (Date.now() - root.beat > 20000) { root.woke = true; root.near = root.now; away.stop(); slept.restart() } root.beat = Date.now() } }
    Timer { id: slept; interval: 30000; onTriggered: root.woke = false }
    LazyLoader {
        active: Extras.windows.includes("phoneaway")
        ExtraWindow {
            id: win
            extra: "phoneaway"; title: "Lock when your phone leaves"; implicitWidth: 520; implicitHeight: 440
            readonly property var list: Bluetooth.devices.values.filter(d => d.paired || d.bonded)
            ColumnLayout {
                anchors.fill: parent; spacing: 8
                ToolHead {
                    title: "Which phone?"; warn: !root.hub?.enabled; about: !root.hub ? "There's no Bluetooth here" : !root.hub.enabled ? "Bluetooth is off" : !root.phone ? "Nothing happens until you pick one" : root.now ? root.phone.n + " is here" : root.phone.n + " isn't connected, so nothing happens"
                    PillButton { visible: root.phone !== null; text: "None"; onClicked: root.pick(null) }
                }
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: rows.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: rows
                        width: parent.width; spacing: 4
                        Repeater {
                            model: win.list
                            PickRow { required property var modelData; Layout.fillWidth: true; implicitHeight: 48; icon: /phone/.test(modelData.icon ?? "") ? "smartphone" : "bluetooth"; title: modelData.name || modelData.address; on: root.phone?.a === modelData.address; onClicked: root.pick({ a: modelData.address, n: modelData.name || "Your phone" }) }
                        }
                    }
                }
                Label { visible: !win.list.length; text: "Pair your phone first, in the Bluetooth settings"; color: Theme.subtext }
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; font.pixelSize: Theme.px(12); text: "It has to stay connected by itself, and not every phone does. An empty phone counts as gone too" }
            }
        }
    }
}
