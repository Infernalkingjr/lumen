import QtQuick
import QtQuick.Layouts

// The small heading on a widget card.
RowLayout {
    property alias icon: i.name
    property alias text: l.text
    property color tint: Theme.accent
    spacing: 8
    Icon { id: i; size: 18; filled: true; color: parent.tint }
    Label { id: l; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
}
