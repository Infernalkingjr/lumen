import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C
import Quickshell.Widgets
import ".."

ExtraWindow {
    id: win
    extra: "forumscenes"; title: "Scenes from the forum"; implicitWidth: 900; implicitHeight: 660
    property string tab: "all"           // all | battle
    property string tag: ""
    property int page: 1
    property bool more: false
    property bool busy: false
    property var items: []
    property var battle: null
    property var day: null
    property string wrong: ""
    readonly property bool can: Forum.knows("scenes")
    readonly property var trial: ScenesTrial.now
    property real clock: Date.now()
    Timer { running: win.trial !== null; interval: 1000; repeat: true; triggeredOnStart: true; onTriggered: win.clock = Date.now() }
    readonly property string left: { const s = Math.max(0, Math.ceil(((trial?.ends ?? 0) - clock) / 1000)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    onCanChanged: load()
    Component.onCompleted: load()
    function load() {
        if (!can) return;
        busy = true;
        const t = tag, p = page;
        Forum.send(Object.assign({ do: "items", kind: "scene", page: p }, t ? { tag: t } : {}), a => { if (!win || t !== win.tag || p !== win.page) return; win.busy = false; win.wrong = a.error ?? ""; if (!a.error) { win.items = p > 1 ? win.items.concat(a.items) : a.items; win.more = a.more } });
        if (!battle) Forum.send({ do: "battle" }, a => { if (win && !a.error) win.battle = a.battle });
        if (!day) Forum.send({ do: "day" }, a => { if (win && !a.error) win.day = a.item });
    }
    function pick(t) { tag = tag === t ? "" : t; page = 1; items = []; load() }
    function vote(id) { Forum.send({ do: "vote", item: id }, a => { if (!win) return; win.wrong = a.error ?? ""; if (!a.error) win.battle = a.battle }) }

    component Shot: ClippingRectangle {
        id: shot
        property var scene
        property string pic: ""
        radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.07)
        Component.onCompleted: if (scene?.pic) Forum.send({ do: "pic", id: scene.id }, a => { if (shot && a.path) shot.pic = "file://" + a.path })
        Image { anchors.fill: parent; source: shot.pic; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(640, 400) }
        Icon { anchors.centerIn: parent; visible: !shot.pic; name: "wallpaper"; size: 28; color: Theme.muted }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 11
        RowLayout {
            Layout.fillWidth: true; spacing: 7
            Label { text: "Scenes from the forum"; font.pixelSize: Theme.px(19); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { visible: win.can; text: "All"; primary: win.tab === "all"; onClicked: win.tab = "all" }
            PillButton { visible: win.can; text: "Desktop battle"; primary: win.tab === "battle"; onClicked: win.tab = "battle" }
        }
        Rectangle {
            visible: win.trial !== null; Layout.fillWidth: true; implicitHeight: 52; radius: Theme.r(16); color: Theme.alpha(Theme.accent, 0.18)
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 10 }
                spacing: 8
                Icon { name: "timer"; size: 19; color: Theme.accent }
                Label { text: "Trying " + (win.trial?.name ?? "") + ". Your own desktop is back in " + win.left; Layout.fillWidth: true }
                PillButton { text: "Go back now"; onClicked: ScenesTrial.back() }
                PillButton { text: "Keep it"; primary: true; onClicked: ScenesTrial.keep() }
            }
        }
        Label { visible: text !== ""; Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.wrong || ScenesTrial.wrong ? Theme.red : Theme.subtext; text: win.wrong || ScenesTrial.wrong || (!Forum.on ? "Connect the forum first, in Settings" : !win.can ? "The forum can't do this yet. It comes with its next version" : "") }
        Flow {
            visible: win.can && win.tab === "all"; Layout.fillWidth: true; spacing: 6
            Repeater { model: ["dark", "light", "calm", "cozy", "colourful", "minimal", "nature", "pixel", "retro", "space"]; PillButton { required property string modelData; implicitHeight: 28; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); primary: win.tag === modelData; onClicked: win.pick(modelData) } }
        }
        GridView {
            id: grid
            visible: win.tab === "all"
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / 3); cellHeight: Math.round(cellWidth * 0.62) + 62
            // the scene of the day goes first
            model: win.can ? (win.day && !win.tag ? [win.day, ...win.items.filter(i => i.id !== win.day.id)] : win.items) : []
            C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }
            onAtYEndChanged: if (atYEnd && win.more && !win.busy) { win.page++; win.load() }
            Label { anchors.centerIn: parent; visible: win.can && !win.busy && grid.count === 0; text: "None with that tag yet"; color: Theme.muted }
            delegate: Item {
                id: s
                required property var modelData
                width: grid.cellWidth; height: grid.cellHeight
                Shot {
                    id: big
                    anchors { left: parent.left; right: parent.right; top: parent.top; rightMargin: 12 }
                    height: Math.round(grid.cellWidth * 0.62) - 8; scene: s.modelData
                    Rectangle { visible: s.modelData.id === win.day?.id; anchors { left: parent.left; top: parent.top; margins: 9 } width: today.implicitWidth + 18; height: 25; radius: Theme.r(12); color: Theme.accent; Label { id: today; anchors.centerIn: parent; text: "Scene of the day"; color: Theme.accentFg; font.pixelSize: Theme.px(11); font.weight: Font.Bold } }
                }
                RowLayout {
                    anchors { left: parent.left; right: parent.right; top: big.bottom; topMargin: 7; leftMargin: 4; rightMargin: 14 }
                    ColumnLayout {
                        spacing: 0; Layout.fillWidth: true
                        Label { text: s.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { text: s.modelData.by; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
                    }
                    PillButton { implicitHeight: 29; text: "Try"; enabled: win.trial === null && !ScenesTrial.loading && !Scenes.busy; onClicked: ScenesTrial.start(s.modelData.id) }
                    PillButton { implicitHeight: 29; icon: "open_in_browser"; onClicked: { Extras.shut("forumscenes"); Forum.browse("/i/" + s.modelData.id) } }
                }
            }
        }
        ColumnLayout {
            visible: win.tab === "battle"; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.subtext; text: win.battle ? "One vote each, until " + Qt.formatDate(new Date(win.battle.ends * 1000 - 1000), "dddd") + ". " + (win.battle.own ? "One of them is yours, so you can't vote this time" : win.battle.votes ? "Press the other one to change yours" : "You see the votes once you've picked") : win.can ? "It starts once there are two scenes on the forum" : "" }
            RowLayout {
                visible: win.battle !== null; Layout.fillWidth: true; spacing: 14
                Repeater {
                    model: win.battle ? ["a", "b"] : []
                    ColumnLayout {
                        id: side
                        required property string modelData
                        required property int index
                        readonly property var it: win.battle?.[modelData] ?? {}
                        readonly property bool mine: win.battle?.mine === it.id
                        Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 8
                        Shot { Layout.fillWidth: true; implicitHeight: width * 0.6; scene: side.it; border.width: side.mine ? 3 : 0; border.color: Theme.accent }
                        Label { text: side.it.name + " by " + side.it.by; font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.leftMargin: 4 }
                        RowLayout {
                            spacing: 8
                            PillButton { visible: win.battle?.own !== true; text: side.mine ? "Your vote" : "This one"; icon: side.mine ? "check" : ""; primary: !side.mine; enabled: !side.mine; onClicked: win.vote(side.it.id) }
                            PillButton { text: "Try"; enabled: win.trial === null && !ScenesTrial.loading; onClicked: ScenesTrial.start(side.it.id) }
                            Label { visible: !!win.battle?.votes; text: { const n = win.battle?.votes?.[side.index] ?? 0; return n === 1 ? "1 vote" : n + " votes" } color: Theme.subtext }
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
