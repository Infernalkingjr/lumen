import QtQuick
import QtQuick.Layouts
import ".."

// What the phone may do for this computer. The switches are Phone Link's own, so they count without Lumen too
ExtraWindow {
    id: win
    extra: "phonehub"; title: "What the phone does here"; implicitWidth: 560; implicitHeight: 640
    readonly property var list: [
        { id: "touchpad", icon: "touch_app", name: "Touchpad", about: "Moves the pointer. It stops while something here asks you a question" },
        { id: "screen", icon: "add_to_queue", name: "Second screen", about: "Put windows on the phone, left or right of here" },
        { id: "camera", icon: "videocam", name: "Camera", about: "For calls. Needs a v4l2loopback camera" },
        { id: "scan", icon: "document_scanner", name: "Scan a sheet", about: "Lands in Downloads, Phone, Scans as a PDF" },
        { id: "photos", icon: "photo_library", name: "New photos", about: "Come over when you take them, into Downloads, Phone, Photos" },
        { id: "phonenotes", icon: "notifications", name: "Its notifications", about: "From the apps you pick on the phone. No login codes" },
        { id: "texts", icon: "sms", name: "Texts", about: "Read and answer them here, when you open them" },
        { id: "safe", icon: "lock", name: "Locked folders", about: "They open with a tap on the phone" }
    ]
    property var allow: null         // null: not known yet
    property var live: []
    property string problem: ""
    property bool fresh: false       // this Phone Link knows them
    Component.onCompleted: Phone.check()
    PhoneDo { id: look; onSaid: j => {
        if (j.error) { win.problem = j.error; return }
        if (j.length !== undefined) { const all = Array.from(j), d = all.find(d => d.name === Phone.phone?.name) ?? all[0]; win.allow = d ? d.allow : {} } else { win.fresh = j.live !== undefined; win.live = Array.from(j.live ?? []) }
    } }
    PhoneDo { id: change; onSaid: j => { win.problem = j.error ?? ""; look.ask(["devices"]) } }
    Timer { interval: 4000; repeat: true; running: !Sys.locked; triggeredOnStart: true; onTriggered: { look.ask(win.beat ? ["devices"] : ["status"]); win.beat = !win.beat; if (!win.allow) interval = 300; else interval = 4000 } }
    property bool beat: false
    ColumnLayout {
        anchors.fill: parent; spacing: 6
        ToolHead {
            title: Phone.known ? Phone.name : "Your phone"; warn: win.problem !== "" || Phone.ready && (!Phone.known || !Phone.on) || !win.fresh && win.allow !== null
            about: win.problem || (win.live.length ? "On now: " + win.live.map(l => (win.list.find(x => x.id === l.what)?.name ?? l.what).toLowerCase()).join(", ") : win.allow && !win.fresh && Phone.on ? "This needs the newer Phone Link, on both" : Phone.seen)
            PillButton { visible: win.live.length > 0; icon: "stop_circle"; text: "Stop"; danger: true; busy: change.running; onClicked: { win.live = []; change.ask(["stop"]) } }
        }
        Item { implicitHeight: 4 }
        Repeater {
            model: win.list
            PickRow {
                id: row
                required property var modelData
                readonly property bool yes: win.allow?.[modelData.id] === true
                function flip() { if (!win.fresh || !Phone.known) return; const want = !yes; win.allow = Object.assign({}, win.allow, { [modelData.id]: want }); change.ask([want ? "allow" : "deny", change.to, modelData.id]) }
                Layout.fillWidth: true; implicitHeight: 54; icon: modelData.icon; title: modelData.name; about: modelData.about; on: win.live.some(l => l.what === modelData.id); opacity: win.fresh && Phone.known ? 1 : 0.5
                onClicked: flip()
                Switch { on: row.yes; onToggled: row.flip() }
            }
        }
        Item { Layout.fillHeight: true }
        Label { text: "Then start it on the phone, on the page Phone. Everything ends when this computer locks."; color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
    }
}
