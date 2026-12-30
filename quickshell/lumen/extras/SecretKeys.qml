import QtQuick
import ".."

// Listens in the launcher for the old code: up up down down left right left right b a
Item {
    property int at: 0
    readonly property var code: [Qt.Key_Up, Qt.Key_Up, Qt.Key_Down, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right, Qt.Key_Left, Qt.Key_Right, Qt.Key_B, Qt.Key_A]
    Keys.onPressed: e => {
        e.accepted = false; at = e.key === code[at] ? at + 1 : e.key === code[0] ? (at === 2 ? 2 : 1) : 0;
        if (at === code.length) { at = 0; e.accepted = true; Extras.perform("secretcode", "open") }
    }
}
