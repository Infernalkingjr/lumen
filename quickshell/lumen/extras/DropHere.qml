import QtQuick
import ".."

// What an empty window shows where a file goes
Column {
    id: d
    property string icon
    property string text
    anchors.centerIn: parent; spacing: 8
    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: d.icon; size: 44; color: Theme.alpha(Theme.text, 0.25) }
    Label { anchors.horizontalCenter: parent.horizontalCenter; text: d.text; color: Theme.muted }
}
