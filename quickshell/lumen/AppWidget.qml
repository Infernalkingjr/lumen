import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// A widget sent by a connected app. Always the same layout; the app only fills it in.
ColumnLayout {
    id: w
    property string app
    readonly property var d: Apps.widgets[app] ?? ({ title: "", value: "", text: "", icon: "", image: "", tone: "accent", progress: -1, rows: [], actions: [] })
    readonly property color tint: Apps.toneColor(d.tone)
    spacing: 8

    TapHandler { enabled: w.d.canOpen === true; onTapped: Apps.run(w.app, "open", "widget") }

    WidgetTitle { icon: w.d.icon; text: w.d.title; tint: w.tint; Layout.fillWidth: true }
    ClippingRectangle {
        visible: Apps.pic(w.d.image) !== ""
        Layout.fillWidth: true; implicitHeight: 130; radius: 14; color: Theme.alpha(Theme.text, 0.05)
        Image { anchors.fill: parent; source: Apps.pic(w.d.image); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 576 }
    }
    Label { visible: text !== ""; text: w.d.value; font.family: Theme.big; font.pixelSize: Theme.bigPx(30); font.weight: Font.Bold; Layout.fillWidth: true }
    Label { visible: text !== ""; text: w.d.text; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 6; Layout.fillWidth: true }
    Rectangle {
        visible: w.d.progress >= 0
        Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.alpha(Theme.text, 0.12)
        Rectangle { width: parent.width * Math.max(0, w.d.progress); height: parent.height; radius: 3; color: w.tint }
    }
    Repeater {
        model: w.d.rows
        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            Icon { visible: row.modelData.icon !== ""; name: row.modelData.icon; size: 16; color: Apps.toneColor(row.modelData.tone) }
            Label { text: row.modelData.text; font.pixelSize: 12; Layout.fillWidth: true }
            Label { visible: text !== ""; text: row.modelData.value; font.pixelSize: 12; color: Theme.subtext; font.features: { "tnum": 1 } }
        }
    }
    AppButtons { visible: w.d.actions.length > 0; app: w.app; from: "widget"; actions: w.d.actions }
}
