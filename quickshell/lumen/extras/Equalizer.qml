import QtQuick
import Quickshell
import ".."

// Only keeps the filter awake: it's in Shaper.qml, its sliders are on the Sound page
Scope { Component.onCompleted: Shaper.on }
