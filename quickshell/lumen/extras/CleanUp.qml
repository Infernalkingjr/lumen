import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// What old packages take up. Nothing is removed here: a terminal shows what would go, and asks
ExtraWindow {
    id: win
    extra: "cleanup"; title: "Old packages"; implicitWidth: 640; implicitHeight: 600
    property var j: null
    property string problem: ""
    Asks { id: ask; file: "round5.py"; Component.onCompleted: ask.ask(["leftovers"]); onSaid: j => { win.problem = j.error ?? ""; if (!j.error) win.j = j } }
    function big(n) { return n >= 1073741824 ? (n / 1073741824).toFixed(1) + " GB" : n >= 1048576 ? Math.round(n / 1048576) + " MB" : Math.round(n / 1024) + " kB" }
    function term(what) { Quickshell.execDetached(["foot", "-e", "sh", "-c", '"$HOME/.local/bin/lumen" leftovers "$1"; printf "\\nEnter closes this "; read -r _', "sh", what]) }
    component Part: Rectangle {
        id: p
        property string icon
        property string title
        property string about
        property string button
        signal go()
        Layout.fillWidth: true; implicitHeight: 64; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
        RowLayout {
            anchors { fill: parent; leftMargin: 16; rightMargin: 14 } spacing: 14
            Icon { name: p.icon; size: 22; color: Theme.accent }
            ColumnLayout { spacing: 1; Layout.fillWidth: true; Label { text: p.title; font.weight: Font.DemiBold; Layout.fillWidth: true } Label { text: p.about; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true } }
            PillButton { visible: p.button !== ""; icon: "terminal"; text: p.button; onClicked: p.go() }
        }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 10
        ToolHead {
            title: "Old packages"; warn: win.problem !== ""; about: win.problem || (!win.j ? "Looking" : "A terminal shows what would go, and asks before it does anything")
            PillButton { icon: "refresh"; busy: ask.running; onClicked: ask.ask(["leftovers"]) }
        }
        Part {
            visible: win.j !== null; icon: "inventory_2"; title: win.j?.cache === null ? "Downloaded packages" : win.big(win.j?.cache ?? 0) + " of downloaded packages"
            about: !win.j?.tool ? "paccache isn't here. It comes with pacman-contrib" : win.j.free ? win.big(win.j.free) + " of it is older than the last three of each" : "Only the last three of each, so nothing to do"
            button: win.j?.tool && win.j.free ? "Clear old ones" : ""; onGo: win.term("cache")
        }
        Part {
            visible: win.j !== null; icon: "deployed_code"; title: !win.j?.alone.length ? "Nothing is left over" : win.j.alone.length + " left over, " + win.big(win.j.alone.reduce((n, p) => n + p.size, 0))
            about: win.j?.alone.length ? "They came with something that's gone. Read the list: you may use one" : "Every package is one you asked for, or one that's needed"; button: win.j?.alone.length ? "Look at removing" : ""; onGo: win.term("alone")
        }
        Part { visible: (win.j?.news.length ?? 0) > 0; icon: "difference"; title: win.j?.news.length + (win.j?.news.length === 1 ? " settings file has" : " settings files have") + " a newer one next to it"; about: (win.j?.news ?? []).map(n => n.split("/").pop()).join(", "); button: "Compare"; onGo: win.term("news") }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; model: win.j?.alone ?? []; boundsBehavior: Flickable.StopAtBounds
            delegate: RowLayout {
                required property var modelData
                width: ListView.view.width; height: 34; spacing: 12
                Label { text: modelData.name; Layout.preferredWidth: 190; Layout.leftMargin: 8 }
                Label { text: modelData.about; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                Label { text: win.big(modelData.size); color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.rightMargin: 8 }
            }
        }
    }
}
