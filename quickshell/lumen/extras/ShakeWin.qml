import QtQuick
import Quickshell
import ".."

// A window that's shaken while it's dragged hides the others. All in Drags.qml
Scope { Component.onCompleted: Drags.use("shakewin", true); Component.onDestruction: Drags.use("shakewin", false) }
