import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

// Alt+Tab with live pictures. See Switcher.qml
Item {
    id: root
    readonly property real wide: (Hyprland.focusedMonitor?.width ?? 1920) / (Hyprland.focusedMonitor?.scale ?? 1)
    readonly property int cell: 224
    readonly property int cols: Math.max(1, Math.min(Switcher.shown.length || 1, Math.floor((wide - 120) / cell), Switcher.shown.length > 5 ? Math.max(4, Math.ceil(Switcher.shown.length / 3)) : 5))
    readonly property int rows: Math.ceil((Switcher.shown.length || 1) / cols)
    implicitWidth: Math.max(300, cols * cell) + 24
    implicitHeight: Math.min(rows, 3) * 186 + 24 + (field.visible ? 44 : 0)
    focus: true
    Component.onCompleted: forceActiveFocus()
    Component.onDestruction: Switcher.query = ""
    Keys.onReleased: e => { if (e.key === Qt.Key_Alt || e.key === Qt.Key_Meta) { Switcher.let_go(); e.accepted = true } }
    Keys.onPressed: e => {
        const n = Switcher.shown.length, by = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -cols, [Qt.Key_Down]: cols, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 }[e.key];
        if (by !== undefined) { const to = Switcher.at + by; if (Math.abs(by) === 1) { if (n) Switcher.at = (to + n) % n } else if (to >= 0 && to < n) Switcher.at = to }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Switcher.go(Switcher.shown[Switcher.at]);
        else if (e.key === Qt.Key_Escape) Lumen.close();      // Alt is down, so the island doesn't see it as Escape
        else if (e.key === Qt.Key_Backspace) Switcher.query = Switcher.query.slice(0, -1);
        else if (e.key === Qt.Key_Delete) { const t = Switcher.shown[Switcher.at]; if (t) { Switcher.stay = true; Switcher.shut(t) } }
        else { const c = e.text || (e.key >= Qt.Key_A && e.key <= Qt.Key_Z ? String.fromCharCode(e.key).toLowerCase() : ""); if (!c || c < " " || (e.modifiers & Qt.ControlModifier) || (c === " " && !Switcher.query)) return; Switcher.query += c }
        e.accepted = true;
    }
    RowLayout {
        id: field
        visible: Switcher.query !== ""
        x: 24; y: 14; width: parent.width - 48; height: 32
        Icon { name: "search"; size: 19; color: Theme.accent }
        Label { text: Switcher.query; font.pixelSize: Theme.px(16); Layout.fillWidth: true }
        Label { text: "Enter"; color: Theme.muted; font.pixelSize: Theme.px(11) }
    }
    Label { visible: Switcher.shown.length === 0; anchors.centerIn: grid; text: "No window like that"; color: Theme.subtext }
    Flickable {
        id: grid
        x: 12 + Math.max(0, (parent.width - 24 - root.cols * root.cell) / 2); y: 12 + (field.visible ? 44 : 0); width: root.cols * root.cell; height: Math.min(root.rows, 3) * 186
        contentHeight: root.rows * 186; clip: true; interactive: root.rows > 3; boundsBehavior: Flickable.StopAtBounds
        readonly property int row: Math.floor(Switcher.at / root.cols)
        onRowChanged: contentY = Math.max(0, Math.min(contentHeight - height, contentY > row * 186 ? row * 186 : contentY + height < (row + 1) * 186 ? (row + 1) * 186 - height : contentY))
        Behavior on contentY { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        // slides to the picked one
        Rectangle {
            visible: Switcher.shown.length > 0
            x: (Switcher.at % root.cols) * root.cell + 3; y: Math.floor(Switcher.at / root.cols) * 186 + 3; width: root.cell - 6; height: 180; radius: Theme.r(20)
            color: Theme.alpha(Theme.accent, 0.16); border.width: 2; border.color: Theme.accent
            Behavior on x { NumberAnimation { duration: Theme.ms(150); easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Theme.ms(150); easing.type: Easing.OutCubic } }
        }
        Repeater {
            model: ScriptModel { values: Switcher.shown }
            Item {
                id: w
                required property var modelData
                required property int index
                readonly property bool on: Switcher.at === index
                x: (index % root.cols) * root.cell; y: Math.floor(index / root.cols) * 186; width: root.cell; height: 186
                property bool there: false
                Component.onCompleted: Qt.callLater(() => there = true)
                Behavior on x { enabled: Motion.on && w.there; NumberAnimation { duration: Motion.move; easing.type: Easing.OutQuint } }
                Behavior on y { enabled: Motion.on && w.there; NumberAnimation { duration: Motion.move; easing.type: Easing.OutQuint } }
                Item {
                    id: box
                    x: 12; y: 12; width: parent.width - 24; height: 126
                    readonly property real r: shot.sourceSize.width > 0 ? shot.sourceSize.width / shot.sourceSize.height : 1.6
                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: Math.min(box.width, box.height * box.r); height: width / box.r; radius: Theme.r(10); color: Theme.surface2
                        ScreencopyView { id: shot; anchors.fill: parent; captureSource: w.modelData?.wayland ?? null; live: w.on || Switcher.shown.length <= 8 }
                        IconImage { anchors.centerIn: parent; implicitSize: 44; visible: !shot.hasContent; source: Hidden.icon(Hidden.app(w.modelData)) }
                    }
                }
                RowLayout {
                    x: 14; y: 145; width: parent.width - 28; height: 26; spacing: 7
                    IconImage { implicitSize: 18; source: Hidden.icon(Hidden.app(w.modelData)) }
                    Label { text: w.modelData?.title || Hidden.name(w.modelData); font.pixelSize: Theme.px(12); font.weight: w.on ? Font.DemiBold : Font.Normal; Layout.fillWidth: true }
                    Icon { visible: Hidden.isHidden(w.modelData); name: "visibility_off"; size: 15; color: Theme.subtext }
                }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor; property point was: Qt.point(-1, -1)
                               onPointChanged: { const p = point.scenePosition; if (was.x >= 0 && (Math.abs(p.x - was.x) > 2 || Math.abs(p.y - was.y) > 2)) Switcher.at = w.index; was = Qt.point(p.x, p.y) } }
                TapHandler { onTapped: Switcher.go(w.modelData) }
                TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: { Switcher.stay = true; Switcher.shut(w.modelData) } }
            }
        }
    }
}
