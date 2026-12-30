import QtQuick

// Put this next to a row or column, and what's in it glides when it has to make room (Motion).
QtObject {
    id: all
    required property Item row
    property bool down: false            // a column
    property bool pops: true
    property bool unfolds: false         // a column that opens from its top
    property real origin: 0              // what stays in place while the row gets wider: its middle, for one that's centred
    property int time: Motion.move
    property real shown: 0
    property var had: []
    function since() { return Date.now() - shown }
    function look() {
        if (!Motion.on) return;
        const now = Array.from(row.children);
        for (const c of now) if (!had.includes(c) && !(c instanceof Repeater)) { const g = one.createObject(c, { of: c, all: all }); c.transform = Array.from(c.transform).concat(g) }
        had = now;
    }
    property var one: Component { Glide {} }
    property var watch: Connections { target: all.row; function onChildrenChanged() { all.look() } function onVisibleChanged() { if (all.row.visible) all.shown = Date.now() } }
    property var turned: Connections { target: Motion; function onOnChanged() { all.look() } }
    Component.onCompleted: { shown = Date.now(); look() }
}
