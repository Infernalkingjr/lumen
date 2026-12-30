import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../lock/Plan.js" as Plan

// Where the parts of Lumen's own lock screen are. It writes ~/.config/lumen/lock-plan.json; lock/Plan.js says what may be in there
ExtraWindow {
    id: win
    extra: "lockedit"; title: "Arrange the lock screen"; implicitWidth: 900; implicitHeight: 690
    property var plan: ({})
    property string at: "clock"
    readonly property var part: Plan.get(at)
    readonly property bool own: Extras.on("lockscreen") && Extras.opt("lockscreen", "own") === true
    // what's there at all, besides what's left out here
    readonly property var there: ({ clock: true, words: true, song: true, corner: true, cards: Extras.on("lockcards"), note: Extras.on("locknotes") })
    Kept { id: file; name: "lock-plan"; onRead: t => win.plan = Plan.clean(JSON.parse(t)) }
    function put(id, c) { const o = Object.assign({}, plan); o[id] = Object.assign({}, o[id], c); plan = Plan.clean(o); file.keep(plan) }
    function back(id) { const o = Object.assign({}, plan); delete o[id]; plan = o; file.keep(o) }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Lock screen"; warn: !win.own; about: win.own ? "Pull things where you want them. Scroll for the size" : "This is for Lumen's own lock screen, and that one is off"
            PillButton { visible: !win.own; icon: "lock"; text: "Turn it on"; primary: true; onClicked: { Extras.setOn("lockscreen", true); Extras.set("lockscreen", "own", true) } }
            PillButton { visible: Object.keys(win.plan).length > 0; icon: "restart_alt"; text: "As it was"; onClicked: { win.plan = ({}); file.keep(({})) } }
            PillButton { visible: win.own; icon: "lock"; text: "Lock now"; onClicked: { Extras.shut("lockedit"); Lumen.lock() } }
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            Rectangle {
                id: board
                readonly property real ratio: win.screen ? win.screen.width / win.screen.height : 16 / 9
                anchors.centerIn: parent; width: Math.min(parent.width, parent.height * ratio); height: width / ratio; clip: true; color: "#101014"
                readonly property real u: width / 1920
                Image { anchors.fill: parent; source: Lumen.wallpaper ? Lumen.thumb(Lumen.wallpaper) : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.42 }
                Repeater {
                    model: Plan.PARTS
                    Rectangle {
                        id: box
                        required property var modelData
                        readonly property var mine: win.plan[modelData.id] ?? ({})
                        readonly property real s: mine.s ?? 1
                        readonly property bool here: win.there[modelData.id] && !mine.off
                        readonly property bool on: win.at === modelData.id
                        visible: win.there[modelData.id]
                        width: modelData.w * board.u * s; height: modelData.h * board.u * s
                        x: Plan.edge((mine.x ?? modelData.x) * board.width, width, board.width, 8 * board.u); y: Plan.edge((mine.y ?? modelData.y) * board.height, height, board.height, 8 * board.u)
                        z: modelData.stays ? 2 : on ? 1 : 0
                        radius: Theme.r(Math.min(height / 2, 22)); color: Theme.alpha(Theme.bg, here ? 0.78 : 0.3); border.width: on ? 2 : 1; border.color: on ? Theme.accent : Theme.alpha(Theme.text, 0.2); opacity: here ? 1 : 0.55
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Label { visible: box.modelData.stays === true; anchors.horizontalCenter: parent.horizontalCenter; text: Theme.time(new Date()).split(" ")[0]; font.family: Theme.big; font.weight: Font.Bold; font.pixelSize: Math.max(8, box.height * 0.42) }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter; spacing: 5
                                Icon { visible: box.width > 40; name: box.here ? box.modelData.icon : "visibility_off"; size: Math.max(9, Math.min(17, box.height * 0.7)); color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                                Label { visible: box.width > implicitWidth + 30; text: box.modelData.name; font.pixelSize: Math.max(8, Math.min(Theme.px(12), box.height * 0.6)); anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor; preventStealing: true
                            property point grab
                            property bool moved: false
                            onPressed: e => { win.at = box.modelData.id; const p = mapToItem(board, e.x, e.y); grab = Qt.point(p.x - box.x - box.width / 2, p.y - box.y - box.height / 2); moved = false }
                            onPositionChanged: e => {
                                const p = mapToItem(board, e.x, e.y); let x = (p.x - grab.x) / board.width, y = (p.y - grab.y) / board.height;
                                if (!moved && Math.abs(p.x - grab.x - box.x - box.width / 2) + Math.abs(p.y - grab.y - box.y - box.height / 2) < 4) return;
                                moved = true; if (Math.abs(x - 0.5) < 0.012) x = 0.5; if (Math.abs(y - 0.5) < 0.012) y = 0.5;      // it likes the middle
                                win.put(box.modelData.id, { x: Math.round(Math.max(0, Math.min(1, x)) * 1000) / 1000, y: Math.round(Math.max(0, Math.min(1, y)) * 1000) / 1000 });
                            }
                            onWheel: e => { win.at = box.modelData.id; win.put(box.modelData.id, { s: Math.round(Math.max(box.modelData.least, Math.min(box.modelData.most, box.s + (e.angleDelta.y > 0 ? 0.05 : -0.05))) * 100) / 100 }) }
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 14
            Icon { name: win.part.icon; size: 22; color: Theme.accent }
            Label { text: win.part.name; font.weight: Font.DemiBold; Layout.preferredWidth: 170 }
            Slider {
                readonly property real s: win.plan[win.at]?.s ?? 1
                Layout.fillWidth: true; icon: "open_in_full"; value: (s - win.part.least) / (win.part.most - win.part.least); text: Math.round(s * 100) + "%"
                onMoved: v => win.put(win.at, { s: Math.round((win.part.least + v * (win.part.most - win.part.least)) * 20) / 20 }); onIconClicked: win.put(win.at, { s: 1 })
            }
            PillButton {
                readonly property bool off: win.plan[win.at]?.off === true
                Layout.preferredWidth: 150; enabled: win.part.stays !== true; icon: win.part.stays ? "lock" : off ? "visibility_off" : "visibility"; text: win.part.stays ? "Always there" : off ? "Left out" : "Shown"
                onClicked: win.put(win.at, { off: !off })
            }
            IconButton { icon: "undo"; opacity: win.plan[win.at] ? 1 : 0.3; onClicked: win.back(win.at) }
        }
    }
}
