import QtQuick
import Quickshell

// A list whose rows glide when others come and go (Motion). `rows` is what's in it and `key` the name of what makes one different
// from the others. Classic, or with two alike in it, it's the plain list it has always been
ListView {
    id: l
    property var rows: []
    property string key: "id"
    readonly property bool smooth: Motion.on && new Set(rows.map(r => r[key])).size === rows.length
    model: smooth ? same : rows
    ScriptModel { id: same; objectProp: l.key; values: l.smooth ? l.rows : [] }
    onRowsChanged: glide.changed()
    RowGlide { id: glide; list: l }
}
