pragma Singleton
import QtQuick
import Quickshell

// The password prompt, for the rest of Lumen: only whether there is one, and what it's about. What's typed is never in here, there's nothing
// here to answer it with, and no IPC reaches it. extras/Password.qml fills it in, PasswordPanel.qml has the box
Singleton {
    property var flow: null          // polkit's request that's on the island
    readonly property bool on: flow !== null
    property string screen: ""       // it stays on the screen it came on
    property bool here: false        // it has the keyboard
    property int more: 0             // how many wait behind it
    property bool aside: false       // another program does this already
    property int wait: 120000        // without a key for this long, the answer is no
    signal typed()                   // a key was pressed, not which
    signal dropped()                 // Escape or Cancel
}
