import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import ".."

// What goes beside this window: your other windows and your apps, and you type to find one. If something else is there already, the two get a workspace of their own.
Scope {
    id: root
    property var base: null          // the window it was asked for
    function ask() {
        const a = Hyprland.activeToplevel ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0);
        if (Extras.windows.includes("splitpick")) { Extras.shut("splitpick"); return }
        if (!a || (a.workspace?.id ?? 0) <= 0) { Action.show("splitscreen_right", "Go to a window first"); return }
        base = a; Extras.open("splitpick");
    }
    HotKey { extra: "splitpick"; name: "Pick what goes beside this"; onDown: root.ask() }
    Connections { target: Extras; function onAct(id, what) { if (id === "splitpick") root.ask() } }
    function pick(w, app) {
        Extras.shut("splitpick");
        const a = base?.address ?? "", b = w?.address ?? ""; if (!Hidden.ok(a) || (w && !Hidden.ok(b))) return;
        Binds.run(`local a, b = hl.get_window("address:0x${a}"), ${w ? `hl.get_window("address:0x${b}")` : "nil"} if not a then return end
            local ws, more = a.workspace.id, false
            for _, o in ipairs(hl.get_workspace_windows(a.workspace)) do if o.address ~= a.address and not o.floating and not (b and o.address == b.address) then more = true end end
            if more then ws = 1 while true do local u = hl.get_workspace(tostring(ws)) if not u or #hl.get_workspace_windows(u) == 0 then break end ws = ws + 1 end
                hl.dispatch(hl.dsp.focus({ workspace = ws })) hl.dispatch(hl.dsp.window.move({ workspace = tostring(ws), follow = true, window = a })) end
            for _, o in ipairs({ a, b }) do if o.fullscreen ~= 0 then hl.dispatch(hl.dsp.window.fullscreen({ action = "unset", window = o })) end if o.floating then hl.dispatch(hl.dsp.window.float({ action = "disable", window = o })) end end
            if b then hl.dispatch(hl.dsp.focus({ window = a })) if b.workspace.id ~= ws then hl.dispatch(hl.dsp.window.move({ workspace = tostring(ws), follow = false, window = b })) end hl.dispatch(hl.dsp.focus({ window = b })) else hl.dispatch(hl.dsp.focus({ window = a })) end`);
        if (app) { late.app = app; late.restart() }
    }
    Timer { id: late; property var app: null; interval: 260; onTriggered: { Picks.run(app); app = null } }
    LazyLoader {
        active: Extras.windows.includes("splitpick")
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: Theme.alpha(Theme.bg, 0.55)
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-moment"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            readonly property string q: find.text.trim().toLowerCase()
            readonly property var wins: Hyprland.toplevels.values.filter(t => t !== root.base && (!q || (t.title + " " + Hidden.name(t)).toLowerCase().includes(q))).sort((a, b) => (a.lastIpcObject?.focusHistoryID ?? 99) - (b.lastIpcObject?.focusHistoryID ?? 99)).slice(0, 8)
            readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay && (q ? e.name.toLowerCase().includes(q) : Prefs.dockPins.includes(e.id) || Picks.has(e.id))).sort((a, b) => a.name.toLowerCase().indexOf(q) - b.name.toLowerCase().indexOf(q) || a.name.localeCompare(b.name)).slice(0, 8)
            readonly property int count: wins.length + apps.length
            property int at: 0
            onQChanged: at = 0
            function take(i) { if (i < wins.length) root.pick(wins[i], null); else if (i < count) root.pick(null, apps[i - wins.length]) }
            Component.onCompleted: Hyprland.refreshToplevels()
            MouseArea { anchors.fill: parent; onClicked: Extras.shut("splitpick") }
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(win.width - 80, 4 * 226 + 50); height: col.implicitHeight + 44; radius: Theme.r(28); color: Theme.ground
                NumberAnimation on scale { from: 0.96; to: 1; duration: Theme.ms(170); easing.type: Easing.OutCubic }
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: col
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
                    spacing: 14
                    RowLayout {
                        spacing: 10
                        Icon { name: "splitscreen_right"; size: 22; color: Theme.accent }
                        TextInput {
                            id: find
                            Layout.fillWidth: true; focus: true; clip: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(16); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                            Label { visible: !find.text; text: "What goes beside " + (Hidden.name(root.base) || "this") + "?"; color: Theme.subtext; font.pixelSize: Theme.px(16) }
                            Component.onCompleted: forceActiveFocus()
                            Keys.onEscapePressed: Extras.shut("splitpick")
                            Keys.onReturnPressed: win.take(win.at)
                            Keys.onPressed: e => {
                                const d = e.key === Qt.Key_Tab || e.key === Qt.Key_Right ? 1 : e.key === Qt.Key_Backtab || e.key === Qt.Key_Left ? -1 : e.key === Qt.Key_Down ? 4 : e.key === Qt.Key_Up ? -4 : 0;
                                if (!d) return; e.accepted = true; if (win.count) win.at = Math.abs(d) === 1 ? (win.at + d + win.count) % win.count : Math.max(0, Math.min(win.count - 1, win.at + d));
                            }
                        }
                    }
                    Label { visible: win.count === 0; text: "Nothing like that"; color: Theme.subtext }
                    Flow {
                        Layout.fillWidth: true; spacing: 10; visible: win.wins.length > 0
                        Repeater {
                            model: win.wins
                            Rectangle {
                                id: card
                                required property var modelData
                                required property int index
                                readonly property bool on: win.at === index
                                width: 224; height: 160; radius: Theme.r(16); color: Theme.alpha(on ? Theme.accent : Theme.text, on ? 0.2 : 0.06); border.width: on ? 2 : 0; border.color: Theme.accent
                                ClippingRectangle {
                                    x: 8; y: 8; width: parent.width - 16; height: 114; radius: Theme.r(10); color: Theme.alpha(Theme.text, 0.04)
                                    ScreencopyView { id: pic; anchors.centerIn: parent; captureSource: Hidden.isHidden(card.modelData) ? null : card.modelData.wayland; constraintSize: Qt.size(208, 114); live: true }
                                    IconImage { anchors.centerIn: parent; implicitSize: 40; visible: !pic.hasContent; source: Hidden.icon(Hidden.app(card.modelData)) }
                                }
                                RowLayout {
                                    x: 12; y: 126; width: parent.width - 24; height: 28; spacing: 7
                                    IconImage { implicitSize: 18; source: Hidden.icon(Hidden.app(card.modelData)) }
                                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: card.modelData.title || Hidden.name(card.modelData); font.pixelSize: Theme.px(12) }
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: win.at = card.index; onClicked: win.take(card.index) }
                            }
                        }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 10; visible: win.apps.length > 0
                        Repeater {
                            model: win.apps
                            Rectangle {
                                id: app
                                required property var modelData
                                required property int index
                                readonly property int spot: win.wins.length + index
                                readonly property bool on: win.at === spot
                                width: 224; height: 46; radius: Theme.r(14); color: Theme.alpha(on ? Theme.accent : Theme.text, on ? 0.2 : 0.06); border.width: on ? 2 : 0; border.color: Theme.accent
                                RowLayout {
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 } spacing: 9
                                    IconImage { implicitSize: 24; source: Picks.icon(app.modelData) }
                                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: app.modelData.name; font.pixelSize: Theme.px(13) }
                                }
                                MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: win.at = app.spot; onClicked: win.take(app.spot) }
                            }
                        }
                    }
                }
            }
        }
    }
}
