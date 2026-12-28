import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// One live activity in the open island.
Rectangle {
    id: c
    property var act
    readonly property color tint: Apps.toneColor(act.tone)
    implicitHeight: row.implicitHeight + 20
    radius: Theme.r(16)
    color: hov.hovered && act.canOpen ? Theme.alpha(Theme.text, 0.1) : Theme.alpha(Theme.text, 0.06)
    HoverHandler { id: hov; cursorShape: c.act.canOpen ? Qt.PointingHandCursor : Qt.ArrowCursor }
    MouseArea { anchors.fill: parent; onClicked: if (c.act.canOpen) Apps.run(c.act.app, "open", "activity") }

    RowLayout {
        id: row
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
        spacing: 12
        ClippingRectangle {
            implicitWidth: 34; implicitHeight: 34; radius: Theme.r(10); color: Theme.alpha(c.tint, 0.18)
            Icon { anchors.centerIn: parent; name: c.act.icon; size: 19; filled: true; color: c.tint; visible: Apps.pic(c.act.image) === "" }
            Image { anchors.fill: parent; source: Apps.pic(c.act.image); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(68, 68) }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Label { text: c.act.title; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { visible: c.act.until > 0; text: c.act.until > 0 ? Apps.countdown(c.act) : ""; color: c.tint; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            }
            Label { text: c.act.text || c.act.name; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true }
            Rectangle {
                visible: c.act.progress >= 0
                Layout.fillWidth: true; Layout.topMargin: 4
                implicitHeight: 4; radius: 2; color: Theme.alpha(Theme.text, 0.12)
                Rectangle { width: parent.width * Math.max(0, c.act.progress); height: parent.height; radius: 2; color: c.tint }
            }
        }
        AppButtons { visible: c.act.actions.length > 0; app: c.act.app; from: "activity"; actions: c.act.actions }
    }
}
