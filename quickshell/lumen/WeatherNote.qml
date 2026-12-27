import QtQuick

// Loading, or what went wrong and a way to type another town.
Label {
    visible: Weather.town !== "" && !Weather.ready
    text: Weather.problem ? Weather.problem + ". Click to change it" : "Loading"
    color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 4
    TapHandler { enabled: Weather.problem !== ""; onTapped: Desktop.setTown("") }
    HoverHandler { enabled: Weather.problem !== ""; cursorShape: Qt.PointingHandCursor }
}
