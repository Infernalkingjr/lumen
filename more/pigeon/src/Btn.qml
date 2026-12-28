import QtQuick

// A filled pill with an optional picture.
Rectangle {
    id: btn
    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool quiet: false
    readonly property color ink: primary ? theme.accentForeground : win.ink
    signal clicked()

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 34
    radius: height / 2
    opacity: enabled ? 1 : .5
    color: primary ? (hover.hovered ? Qt.lighter(theme.accent, 1.1) : theme.accent) : quiet && !hover.hovered ? "transparent" : win.veil(hover.hovered ? .15 : .08)
    scale: tap.pressed ? .96 : 1
    Behavior on scale { NumberAnimation { duration: 120 } }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        Icon { visible: btn.icon !== ""; name: btn.icon; size: 18; color: btn.ink; anchors.verticalCenter: parent.verticalCenter }
        Text { text: btn.text; textFormat: Text.PlainText; color: btn.ink; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: btn.clicked() }
}
