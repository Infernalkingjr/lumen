import QtQuick
import QtQuick.Layouts

// One saved layout in Studio: a sketch of where things sit, its name, and what you can do with it.
Rectangle {
    id: c
    property var layout
    readonly property bool current: Layouts.current === layout.name
    property bool naming: false
    signal failed(string why)
    function run(f) { try { f(); failed("") } catch (e) { failed(e.message[0].toUpperCase() + e.message.slice(1)) } }
    implicitHeight: 74; radius: Theme.r(16)
    color: Theme.surface
    border.width: 1; border.color: current ? Theme.accent : Theme.alpha(Theme.text, ma.containsMouse ? 0.2 : 0.08)
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !c.naming; cursorShape: Qt.PointingHandCursor; onClicked: c.run(() => Layouts.use(c.layout.name)) }

    Rectangle {
        id: sketch
        x: 10; anchors.verticalCenter: parent.verticalCenter
        readonly property var screen: c.layout.screen ?? [1920, 1080]
        readonly property real part: Math.min(92 / screen[0], 54 / screen[1])
        width: screen[0] * part; height: screen[1] * part
        radius: Theme.r(7); color: Theme.alpha(Theme.text, 0.07); clip: true
        Repeater {
            model: Object.values(c.layout.widgets).filter(w => w.on && (w.x !== undefined || w.at))
            Rectangle {
                required property var modelData
                readonly property var size: modelData.size ?? [320, 160]
                x: Math.max(1, Math.min(sketch.width - width - 1, (modelData.x ?? modelData.at[0]) * sketch.part)); y: Math.max(1, Math.min(sketch.height - height - 1, (modelData.y ?? modelData.at[1]) * sketch.part))
                width: size[0] * sketch.part; height: size[1] * sketch.part; radius: 2
                color: Theme.alpha(c.current ? Theme.accent : Theme.text, 0.55)
            }
        }
    }
    ColumnLayout {
        anchors { left: sketch.right; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: 12; rightMargin: 8; topMargin: 8; bottomMargin: 6 }
        spacing: 0
        Label { visible: !c.naming; text: c.layout.name; font.weight: Font.DemiBold; Layout.fillWidth: true }
        TextInput {
            id: input
            visible: c.naming
            Layout.fillWidth: true
            clip: true; maximumLength: 80
            color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            font.family: Theme.font; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold
            function done(keep) { if (!c.naming) return; c.naming = false; if (keep) c.run(() => Layouts.rename(c.layout.name, text)) }
            onAccepted: done(true)
            onActiveFocusChanged: if (!activeFocus) done(false)
            Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Escape   // or it closes Studio
            Keys.onEscapePressed: done(false)
        }
        RowLayout {
            spacing: 2; Layout.leftMargin: -6
            IconButton { implicitWidth: 28; implicitHeight: 28; iconSize: 17; icon: "save"; visible: !c.current; onClicked: c.run(() => Layouts.save(c.layout.name)) }
            IconButton { implicitWidth: 28; implicitHeight: 28; iconSize: 17; icon: "edit"; onClicked: { c.naming = true; input.text = c.layout.name; input.forceActiveFocus(); input.selectAll() } }
            IconButton { implicitWidth: 28; implicitHeight: 28; iconSize: 17; icon: "delete"; onClicked: c.run(() => Layouts.remove(c.layout.name)) }
            Label { visible: c.current; text: "In use"; color: Theme.accent; font.pixelSize: Theme.px(11); Layout.leftMargin: 4 }
        }
    }
}
