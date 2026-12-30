import QtQuick
import Quickshell
import ".."

// The front page: the paper's name, its number (the day of the year) and the date, between rules
SkinBox {
    id: s
    readonly property date day: clock.date
    readonly property int number: Math.round((new Date(day.getFullYear(), day.getMonth(), day.getDate()) - new Date(day.getFullYear(), 0, 1)) / 86400000) + 1
    component Small: Text { textFormat: Text.PlainText; font.family: Theme.font; font.pixelSize: 11; color: Theme.text }
    Image { anchors.fill: parent; source: "paper.png"; fillMode: Image.Tile; opacity: 0.28 }
    // closed: a thick rule and a thin one along the edge
    Rectangle { visible: s.shut; y: s.win.bottom ? 0 : parent.height - 3; width: parent.width; height: 3; color: Theme.text }
    Rectangle { visible: s.shut; y: s.win.bottom ? 5 : parent.height - 6; width: parent.width; height: 1; color: Theme.text }
    Item {
        visible: s.open; x: 16; y: 6; width: parent.width - 32; height: 44
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: -1; text: "The Lumen"; font.family: Fonts.use("UnifrakturCook"); font.pixelSize: 27; color: Theme.text }
        Small { anchors.verticalCenter: rule.verticalCenter; anchors.verticalCenterOffset: -14; text: "No. " + s.number }
        Small { anchors { right: parent.right; verticalCenter: rule.verticalCenter; verticalCenterOffset: -14 } text: Qt.formatDate(s.day, parent.width > 420 ? "dddd, d MMMM yyyy" : "d MMM yyyy") }
        Rectangle { id: rule; y: 34; width: parent.width; height: 3; color: Theme.text }
        Rectangle { y: 39; width: parent.width; height: 1; color: Theme.text }
    }
    Rectangle { visible: !s.shut; anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Theme.text }
    SystemClock { id: clock; precision: SystemClock.Hours }
}
