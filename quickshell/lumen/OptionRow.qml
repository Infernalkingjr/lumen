import QtQuick
import QtQuick.Layouts

// A line in Studio with what a widget needs to know. Buttons go inside it.
RowLayout {
    property alias icon: i.name
    property alias text: l.text
    Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4
    spacing: 10
    Icon { id: i; size: 19; color: Theme.subtext }
    Label { id: l; Layout.fillWidth: true; elide: Text.ElideMiddle }
}
