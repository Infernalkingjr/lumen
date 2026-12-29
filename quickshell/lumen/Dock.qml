import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// The dock: pinned apps and what's open. Pointing at an app shows its windows. Off until it's turned on.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        readonly property int size: Prefs.dockSize
        readonly property bool shared: Prefs.place === "bottom"      // the island is down here too: go above it
        readonly property int away: shared ? Prefs.barSize + 14 : 6
        readonly property bool fullscreen: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false
        readonly property bool out: !Prefs.dockHide || near.hovered || over.hovered || peek.app !== ""
        visible: !Game.on && !fullscreen && apps.length > 0 && !(shared && Lumen.panel !== "")
        anchors { bottom: true; left: true; right: true }
        implicitHeight: away + size + 210
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lumen-island"
        mask: Region { item: over_; Region { item: edge } Region { item: peek.app !== "" ? bubble : null } Region { item: peek.app !== "" ? bridge : null } }

        // room for it, unless it hides. A window of its own, because this one is taller than what it takes up
        PanelWindow {
            screen: win.modelData
            visible: win.visible && !Prefs.dockHide
            anchors { bottom: true; left: true; right: true }
            implicitHeight: 1; exclusiveZone: win.size + 14 + (win.shared ? 0 : 0)
            color: "transparent"; mask: Region {}
            WlrLayershell.namespace: "lumen-room"
        }

        // [{ id, wins }]: the pinned ones first, then the rest in the order they were opened
        readonly property var apps: {
            const by = {}, order = [];
            for (const t of Hyprland.toplevels.values) {
                const a = Hidden.app(t);
                if (!a || (!Hidden.isHidden(t) && (t.workspace?.id ?? 0) <= 0)) continue;
                if (!by[a]) { by[a] = []; order.push(a) }
                by[a].push(t);
            }
            const pins = Prefs.dockPins;
            return [...pins, ...order.filter(a => !pins.includes(a))].map(a => ({ id: a, wins: by[a] ?? [] }));
        }
        readonly property var peeked: apps.find(a => a.id === peek.app) ?? null

        function press(a) {
            peek.app = "";
            if (!a.wins.length) { DesktopEntries.heuristicLookup(a.id)?.execute(); return }
            const at = a.wins.findIndex(t => t.address === Hyprland.activeToplevel?.address);
            Hidden.go(a.wins[(at + 1) % a.wins.length]);
        }

        Item { id: edge; anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } width: Math.max(300, over_.width); height: Prefs.dockHide ? 3 : 0; HoverHandler { id: near } }
        QtObject { id: peek; property string app: ""; property real x: 0 }
        Timer { id: openPeek; interval: 350; property string app; property real x; onTriggered: { peek.app = app; peek.x = x } }
        Timer { id: closePeek; interval: 220; running: peek.app !== "" && !over.hovered && !inBubble.hovered && !inBridge.hovered; onTriggered: peek.app = "" }

        Item {
            id: over_
            anchors.horizontalCenter: parent.horizontalCenter
            width: bar.width; height: win.size + 12 + (win.shared ? 0 : win.away)
            y: win.out ? win.height - height - (win.shared ? win.away : 0) : win.height + 4
            Behavior on y { NumberAnimation { duration: Theme.ms(260); easing.type: Easing.OutCubic } }
            HoverHandler { id: over; onHoveredChanged: if (!hovered) openPeek.stop() }
            Rectangle {
                id: bar
                width: row.implicitWidth + 12; height: win.size + 12
                radius: Theme.r(20)
                color: Theme.alpha(Theme.ground, Prefs.opacity)
                border.width: Prefs.edge ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16)
                Behavior on width { NumberAnimation { duration: Theme.ms(260); easing.type: Easing.OutCubic } }
                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 2
                    Repeater {
                        model: ScriptModel { values: win.apps; objectProp: "id" }
                        Item {
                            id: it
                            required property var modelData
                            readonly property bool open: modelData.wins.length > 0
                            readonly property bool active: modelData.wins.some(t => t.address === Hyprland.activeToplevel?.address)
                            readonly property bool away: open && modelData.wins.every(Hidden.isHidden)
                            width: win.size; height: win.size
                            Rectangle { anchors.fill: parent; radius: Theme.r(14); color: Theme.alpha(Theme.text, it.active ? 0.14 : m.containsMouse ? 0.08 : 0) }
                            Image {
                                anchors.centerIn: parent; anchors.verticalCenterOffset: -1
                                width: win.size * 0.7; height: width; sourceSize: Qt.size(96, 96)
                                source: Hidden.icon(it.modelData.id)
                                opacity: it.away ? 0.45 : 1
                                scale: m.pressed ? 0.88 : m.containsMouse ? 1.1 : 1
                                Behavior on scale { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } }
                            }
                            Row {
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1 }
                                spacing: 2
                                Repeater { model: Math.min(3, it.modelData.wins.length); Rectangle { width: it.active ? 6 : 3; height: 3; radius: 1.5; color: it.active ? Theme.accent : Theme.subtext } }
                            }
                            MouseArea {
                                id: m
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                function look() { openPeek.app = it.modelData.id; openPeek.x = it.mapToItem(win.contentItem, it.width / 2, 0).x }
                                onEntered: { look(); if (peek.app !== "") openPeek.triggered(); else openPeek.restart() }
                                onClicked: e => {
                                    openPeek.stop();
                                    if (e.button === Qt.RightButton) { look(); openPeek.triggered() }
                                    else if (e.button === Qt.MiddleButton) DesktopEntries.heuristicLookup(it.modelData.id)?.execute();
                                    else win.press(it.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }

        Loader { active: Extras.on("docktrain"); source: active ? "extras/DockTrain.qml" : ""; x: over_.x; y: over_.y - 29; width: bar.width; height: 30; onLoaded: item.free = Qt.binding(() => win.visible && win.out) }
        // the windows of the app under the pointer, and what can be done with it
        Item { id: bridge; x: bubble.x; width: bubble.width; anchors.top: bubble.bottom; height: 10; HoverHandler { id: inBridge } }
        Rectangle {
            id: bubble
            visible: win.peeked !== null
            readonly property var a: win.peeked ?? { id: "", wins: [] }
            width: col.implicitWidth + 20; height: col.implicitHeight + 20
            x: Math.max(8, Math.min(win.width - width - 8, peek.x - width / 2))
            y: over_.y - height - 8
            radius: Theme.r(18); color: Theme.ground
            border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
            HoverHandler { id: inBubble }
            ColumnLayout {
                id: col
                anchors.centerIn: parent
                spacing: 8
                RowLayout {
                    visible: bubble.a.wins.length > 0
                    spacing: 8
                    Repeater {
                        model: bubble.visible ? bubble.a.wins.slice(0, 5) : []
                        Rectangle {
                            id: pv
                            required property var modelData
                            readonly property bool gone: Hidden.isHidden(modelData)
                            implicitWidth: 172; implicitHeight: 124; radius: Theme.r(12)
                            color: Theme.alpha(Theme.text, pm.containsMouse ? 0.12 : 0.05)
                            Item {
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                                height: 88; clip: true
                                ScreencopyView {
                                    anchors.centerIn: parent
                                    visible: !pv.gone
                                    captureSource: pv.gone ? null : pv.modelData.wayland; live: true
                                    constraintSize: Qt.size(160, 88)
                                }
                                Icon { visible: pv.gone; anchors.centerIn: parent; name: "visibility_off"; size: 26; color: Theme.subtext }
                            }
                            Label { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 } text: pv.modelData.title || Hidden.name(pv.modelData); font.pixelSize: Theme.px(11) }
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { peek.app = ""; Hidden.go(pv.modelData) } }
                            Row {
                                anchors { right: parent.right; top: parent.top; margins: 4 }
                                visible: pm.containsMouse || hideB.hot || closeB.hot
                                spacing: 2
                                Mini { id: hideB; icon: pv.gone ? "visibility" : "visibility_off"; onClicked: pv.gone ? Hidden.show(pv.modelData.address) : Hidden.hide(pv.modelData.address) }
                                Mini { id: closeB; icon: "close"; onClicked: pv.modelData.wayland?.close() }
                            }
                        }
                    }
                }
                RowLayout {
                    spacing: 6
                    Label { text: DesktopEntries.heuristicLookup(bubble.a.id)?.name ?? bubble.a.id; font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.maximumWidth: 200; Layout.leftMargin: 4 }
                    PillButton { text: Prefs.dockPins.includes(bubble.a.id) ? "Unpin" : "Pin"; icon: "keep"; onClicked: Prefs.flip("dockPins", bubble.a.id) }
                    PillButton { text: "Start hidden"; icon: "visibility_off"; primary: Prefs.startHidden.includes(bubble.a.id); onClicked: Prefs.flip("startHidden", bubble.a.id) }
                }
            }
        }
        component Mini: Rectangle {
            id: mini
            property string icon
            readonly property bool hot: mm.containsMouse
            signal clicked()
            width: 24; height: 24; radius: Theme.r(12); color: hot ? Theme.accent : Theme.ground
            Icon { anchors.centerIn: parent; name: mini.icon; size: 15; color: mini.hot ? Theme.accentFg : Theme.text }
            MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mini.clicked() }
        }
    }
}
