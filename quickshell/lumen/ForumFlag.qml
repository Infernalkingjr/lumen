import QtQuick
import Quickshell

// Keeps one switch on the forum the same as an extra here: on while it's on, off when it's turned off.
Scope {
    id: f
    property string extra
    property string key
    property bool asked: false
    readonly property bool can: Forum.knows("status")
    readonly property bool there: Forum.mine[key] === true
    function sync() { if (can && !asked) { asked = true; if (!there) Forum.setMine({ [key]: true }) } }
    onCanChanged: { if (can) sync(); else asked = false }
    // turned off on the forum's page: then it's off here too
    onThereChanged: if (can && asked && !there) Extras.setOn(extra, false)
    Component.onCompleted: sync()
    // Lumen closing isn't turning it off
    Component.onDestruction: if (!Extras.on(extra) && Forum.on) Forum.setMine({ [key]: false })
}
