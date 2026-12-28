import QtQuick
import QtQuick.Layouts

// One scene in Studio.
Rectangle {
    id: c
    property var scene
    property bool naming: false
    readonly property bool current: Scenes.current === scene.name
    signal run(var f)
    implicitHeight: inside.implicitHeight + 24
    radius: Theme.r(18); color: Theme.surface
    border.width: 1; border.color: current ? Theme.accent : Theme.alpha(Theme.text, 0.08)

    component Part: Rectangle {
        id: part
        property string text
        property bool on
        property bool can: true
        signal tapped()
        visible: can
        implicitWidth: word.implicitWidth + 20; implicitHeight: 26; radius: Theme.r(13)
        color: on ? Theme.alpha(Theme.accent, ph.hovered ? 0.34 : 0.24) : Theme.alpha(Theme.text, ph.hovered ? 0.12 : 0.05)
        Label { id: word; anchors.centerIn: parent; text: part.text; font.pixelSize: Theme.px(11); font.weight: Font.Medium; color: part.on ? Theme.text : Theme.muted; font.strikeout: !part.on }
        HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: part.tapped() }
    }
    component Small: IconButton { implicitWidth: 28; implicitHeight: 28; iconSize: 17 }

    ColumnLayout {
        id: inside
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 8
        SceneSketch {
            scene: c.scene
            Layout.fillWidth: true; Layout.preferredHeight: width * 9 / 16
            Rectangle {
                anchors.fill: parent; color: Theme.alpha(Theme.bg, 0.45); opacity: sh.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(120) } }
                PillButton { anchors.centerIn: parent; text: "Switch"; primary: true; onClicked: c.run(() => Scenes.use(c.scene.name)) }
            }
            HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: c.run(() => Scenes.use(c.scene.name)) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 0
            Label { visible: !c.naming; text: c.scene.name; font.weight: Font.DemiBold; font.pixelSize: Theme.px(14); Layout.fillWidth: true }
            TextInput {
                id: input
                visible: c.naming
                Layout.fillWidth: true
                clip: true; maximumLength: 80
                color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                font.family: Theme.font; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold
                function done(keep) { if (!c.naming) return; c.naming = false; const t = text; if (keep) c.run(() => Scenes.rename(c.scene.name, t)) }
                onAccepted: done(true)
                onActiveFocusChanged: if (!activeFocus) done(false)
                Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Escape
                Keys.onEscapePressed: done(false)
            }
            Small { icon: "save"; onClicked: c.run(() => Scenes.save(c.scene.name)) }
            Small { icon: "ios_share"; onClicked: Scenes.share(c.scene.name) }
            Small { icon: "edit"; onClicked: { c.naming = true; input.text = c.scene.name; input.forceActiveFocus(); input.selectAll() } }
            Small { icon: "delete"; onClicked: c.run(() => Scenes.remove(c.scene.name)) }
        }
        // what it changes. Click one to leave that part alone
        Flow {
            Layout.fillWidth: true; spacing: 5
            Part { text: "Look"; can: c.scene.theme !== undefined; on: !c.scene.off.includes("look"); onTapped: c.run(() => Scenes.change(c.scene.name, "look")) }
            Part { text: "Widgets"; can: c.scene.layout !== undefined; on: !c.scene.off.includes("widgets"); onTapped: c.run(() => Scenes.change(c.scene.name, "widgets")) }
            Part { text: c.scene.apps.length === 1 ? "1 app" : c.scene.apps.length + " apps"; can: c.scene.apps.length > 0; on: !c.scene.off.includes("apps"); onTapped: c.run(() => Scenes.change(c.scene.name, "apps")) }
            Part { text: "Hides other windows"; can: c.scene.apps.length > 0 && !c.scene.off.includes("apps"); on: c.scene.others === "hide"; onTapped: c.run(() => Scenes.change(c.scene.name, "others")) }
        }
    }
}
