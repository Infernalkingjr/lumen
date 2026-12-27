import QtQuick
import QtQuick.Layouts

ColumnLayout {
    spacing: 6
    RowLayout {
        Layout.fillWidth: true
        WidgetTitle { icon: "date_range"; text: grid.title + " " + grid.year; Layout.fillWidth: true }
        IconButton { icon: "chevron_left"; implicitWidth: 26; implicitHeight: 26; onClicked: grid.offset-- }
        IconButton { icon: "chevron_right"; implicitWidth: 26; implicitHeight: 26; onClicked: grid.offset++ }
    }
    MonthGrid { id: grid; Layout.alignment: Qt.AlignHCenter; cellW: 41; cellH: 29 }
}
