import QtQuick

// The raised edge of a grey box: light from the top left. `down` is pressed in
Item {
    id: b
    property bool down: false
    property bool deep: true         // two lines instead of one
    component Side: Item {
        id: s
        property color a; property color c
        Rectangle { width: parent.width; height: 1; color: s.a }
        Rectangle { width: 1; height: parent.height; color: s.a }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: s.c }
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: s.c }
    }
    Side { anchors.fill: parent; a: b.down ? "#000000" : "#ffffff"; c: b.down ? "#ffffff" : "#000000" }
    Side { visible: b.deep; anchors { fill: parent; margins: 1 } a: b.down ? "#808080" : "#dfdfdf"; c: b.down ? "#dfdfdf" : "#808080" }
}
