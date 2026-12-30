import QtQuick
import Quickshell
import ".."

// Paper over the screen you're looking at when the last thing on the list gets done (not when it's deleted)
Scope {
    id: c
    property int left: Todo.left
    property int done: Todo.done
    property int was: -1             // how many were left before this change
    property int had: 0
    readonly property string now: left + " " + done
    onNowChanged: later.restart()
    Timer { id: later; interval: 60; running: true; onTriggered: { if (c.was > 0 && c.left === 0 && c.done > c.had) paper.start(); c.was = c.left; c.had = c.done } }
    Paper { id: paper }
}
