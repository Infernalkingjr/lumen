import QtQuick

// around something that has just landed
Rectangle {
    property real round: 10
    radius: round; color: "transparent"; border.width: 3; border.color: Look.accent; antialiasing: true
    SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { from: 1; to: 0.15; duration: 600 } NumberAnimation { to: 1; duration: 600 } }
}
