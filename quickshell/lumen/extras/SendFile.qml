import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// A thin strip at the side of the screen that takes a file. Then you pick a friend, or copy a link that ends
Scope {
    id: root
    property string file: ""
    property string link: ""             // once it's on the forum, for the next friend too
    readonly property string hours: String(Extras.opt("sendfile", "hours"))
    onHoursChanged: link = ""
    function take(urls) { const l = Shelf.local(urls); if (!l.length) return false; file = Shelf.path(l[0]); link = ""; Extras.shut("sendfile"); Qt.callLater(() => Extras.open("sendfile")); return true }
    // then(url) once it's there
    function put(then, failed) {
        if (link) { then(link); return }
        const f = file;
        Forum.send({ do: "link", path: f, hours: Number(hours) }, a => { if (a.error) failed(a); else { if (f === root.file) root.link = a.url; then(a.url) } });
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "sendfile" && what.startsWith("/")) root.take([Shelf.url(what)]) } }
    Variants {
        model: Forum.knows("links") ? Quickshell.screens : []
        PanelWindow {
            id: edge
            required property var modelData
            readonly property bool west: Extras.opt("sendfile", "side") === "left"
            readonly property bool over: drop.containsDrag
            screen: modelData; color: "transparent"; exclusionMode: ExclusionMode.Ignore
            anchors { left: edge.west; right: !edge.west }
            implicitWidth: 190; implicitHeight: 300
            WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "lumen-send"
            mask: Region { item: zone }
            Item {
                id: zone
                width: edge.over ? parent.width : 3; height: parent.height; x: edge.west ? 0 : parent.width - width
                DropArea {
                    id: drop
                    anchors.fill: parent; keys: ["text/uri-list"]
                    onEntered: d => { if (!Shelf.local(d.urls).length) d.accepted = false }
                    onDropped: d => { if (root.take(d.urls)) { d.action = Qt.CopyAction; d.accepted = true } }
                }
            }
            Rectangle {
                width: 170; height: 170; radius: Theme.r(26); color: Theme.ground; border.width: 2; border.color: Theme.accent
                anchors.verticalCenter: parent.verticalCenter
                x: edge.over ? (edge.west ? 10 : parent.width - width - 10) : edge.west ? -width : parent.width
                Behavior on x { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
                visible: x > -width && x < parent.width
                Column {
                    anchors.centerIn: parent; spacing: 9
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "upload_file"; size: 38; color: Theme.accent }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: "To a friend"; font.weight: Font.DemiBold }
                }
            }
        }
    }
    LazyLoader {
        active: Extras.windows.includes("sendfile")
        FriendPicker {
            id: win
            extra: "sendfile"; title: "Send a file"; knows: "links"; ready: root.file !== ""
            property bool copied: false
            onPicked: f => root.put(url => Forum.send({ do: "to", id: f.id, text: Shelf.name(Shelf.url(root.file)) + "\n" + url }, a => { if (win) win.took(f.id, a) }), a => { if (win) win.took(f.id, a) })
            Connections { target: root; function onHoursChanged() { win.sent = []; win.copied = false } }
            top: Component {
                ColumnLayout {
                    spacing: 9
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 54; radius: Theme.r(14); color: Theme.alpha(Theme.text, here.containsDrag ? 0.14 : 0.07)
                        DropArea { id: here; anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (root.take(d.urls)) d.accepted = true } }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 } spacing: 10
                            Icon { name: root.file ? Shelf.icon(Shelf.url(root.file)) : "upload_file"; size: 22; color: Theme.accent }
                            Label { Layout.fillWidth: true; text: root.file ? Shelf.name(Shelf.url(root.file)) : "Drop a file here"; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Label { text: "Gone after"; color: Theme.subtext }
                        Repeater {
                            model: Extras.get("sendfile").opts.find(o => o.key === "hours").options
                            PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: root.hours === String(modelData.v); onClicked: Extras.set("sendfile", "hours", modelData.v) }
                        }
                    }
                    PillButton {
                        implicitHeight: 30; icon: win.copied ? "check" : "link"; text: win.copied ? "Copied" : "Copy a link"; enabled: win.ready && win.ok && !win.busy; busy: win.busy === -1
                        onClicked: { win.said = ""; win.busy = -1; root.put(url => { if (!win) return; win.busy = 0; win.copied = true; Quickshell.execDetached(["wl-copy", "--", url]) }, a => { if (win) win.took(-1, a) }) }
                    }
                    Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; font.pixelSize: Theme.px(11); text: "20 MB at most. Only people with an account on the forum can open it" }
                }
            }
        }
    }
}
