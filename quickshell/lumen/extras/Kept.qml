import QtQuick
import Quickshell.Io
import ".."

// What a widget keeps for itself: a small JSON file in ~/.config/lumen
FileView {
    id: k
    property string name
    property var value
    signal read(string json)         // what was in it. Only what's checked there gets used
    property bool ready: false
    property string got: ""
    property bool up: false          // the file can be there before the widget listens
    function hand() { if (got) read(got); got = "" }
    Component.onCompleted: { up = true; hand() }
    path: name ? Lumen.home + "/.config/lumen/" + name + ".json" : ""
    printErrors: false; blockLoading: true
    function keep(v) { value = v; if (ready) save.restart() }
    onLoaded: { if (ready) return; try { JSON.parse(text()) } catch (e) { console.warn("lumen: bad " + name + ".json", e); return } ready = true; got = text(); if (up) hand() }      // a broken file is left as it is
    onLoadFailed: if (name) ready = true
    property Timer save: Timer { interval: 400; onTriggered: if (k.name) k.setText(JSON.stringify(k.value, null, 2) + "\n") }
    Component.onDestruction: if (save.running && name) setText(JSON.stringify(value, null, 2) + "\n")
}
