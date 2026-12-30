import QtQuick
import QtQuick.Layouts
import ".."

// Something from here to the phone, as a notification there: your own words, or one of the notifications in the control centre
ExtraWindow {
    id: win
    extra: "phonesend"; title: "Send to the phone"; implicitWidth: 520; implicitHeight: 500
    property string problem: ""
    property string done: ""
    readonly property var recent: Notifs.history.slice().reverse().filter(n => n.summary && !String(n.appName).startsWith("Phone")).slice(0, 12)
    function bare(s) { return String(s ?? "").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim() }
    function send(t) { t = t.trim().slice(0, 4000); if (!t || put.running || Sys.locked) return; done = problem = ""; put.ask(["send", put.to, "--text=" + t].filter(Boolean)) }
    Component.onCompleted: { Phone.check(); words.input.forceActiveFocus() }
    PhoneDo { id: put; onSaid: j => { if (j.error) win.problem = j.error; else { words.text = ""; win.done = j.arrived ? "It's there" : j.connected ? "On its way" : "It goes when the phone is back" } } }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead { title: "Send to " + (Phone.known ? Phone.name : "the phone"); warn: win.problem !== ""; about: win.problem || win.done || Phone.seen }
        RowLayout {
            spacing: 8
            Entry { id: words; Layout.fillWidth: true; most: 4000; hint: "A few words, or a link"; onEnter: t => win.send(t) }
            PillButton { icon: "send"; text: "Send"; primary: true; busy: put.running; enabled: words.text.trim() !== "" && Phone.known; onClicked: win.send(words.text) }
        }
        Label { visible: win.recent.length > 0; text: "Or one of these"; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.topMargin: 6 }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 5; model: win.recent; boundsBehavior: Flickable.StopAtBounds
            delegate: PickRow {
                required property var modelData
                width: ListView.view.width; implicitHeight: 50; icon: "notifications"; title: win.bare(modelData.summary); about: win.bare(modelData.body).replace(/\n/g, " ") || modelData.appName
                PillButton { icon: "send_to_mobile"; enabled: Phone.known; onClicked: win.send([win.bare(modelData.summary), win.bare(modelData.body)].filter(Boolean).join("\n")) }
            }
        }
    }
}
