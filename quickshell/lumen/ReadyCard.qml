import QtQuick
import QtQuick.Layouts

// One of the scenes that come with Lumen, in Studio. Its wallpaper moves while the mouse is on it.
Rectangle {
    id: c
    property var scene
    readonly property bool current: Scenes.isNow(scene)
    signal run(var f)
    implicitHeight: inside.implicitHeight + 24
    radius: Theme.r(18); color: Theme.surface
    border.width: 1; border.color: current ? Theme.accent : Theme.alpha(Theme.text, hover.hovered ? 0.2 : 0.08)
    ColumnLayout {
        id: inside
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 2
        SceneSketch { scene: c.scene; playing: hover.hovered; Layout.fillWidth: true; Layout.preferredHeight: width * 9 / 16; Layout.bottomMargin: 6 }
        Label { text: c.scene.name; font.weight: Font.DemiBold; font.pixelSize: Theme.px(14); Layout.fillWidth: true }
        Label { text: c.current ? "In use" : c.scene.about; color: c.current ? Theme.accent : Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: if (!c.current) c.run(() => Scenes.use(c.scene.name)) }
}
