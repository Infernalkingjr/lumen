import QtQuick
import Quickshell
import ".."

// Keeps the shortcuts that were changed in Settings → Keys. Off gives every key back
Scope {
    Component.onCompleted: Shortcuts.use(false)
    Component.onDestruction: if (!Extras.on("keys")) Shortcuts.stop()
}
