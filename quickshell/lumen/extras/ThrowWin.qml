import QtQuick
import Quickshell
import ".."

// A window that's let go while the mouse is fast goes to that edge. All in Drags.qml
Scope { Component.onCompleted: Drags.use("throwwin", true); Component.onDestruction: Drags.use("throwwin", false) }
