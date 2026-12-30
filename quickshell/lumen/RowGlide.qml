import QtQuick

// Rows of a list glide when others come and go, and new ones fade in (Motion). The list itself puts everything in its place at once, and
// only how a row is drawn moves. (With a ListView's own transitions, a row could stay behind over another one when the list changed again.)
QtObject {
    id: g
    required property ListView list
    property real at: 0                  // when what's in it changed last. Scrolling moves rows too, and isn't a reason
    property var had: []
    function changed() { at = Date.now() }
    function soon() { return Motion.on && Date.now() - at < 200 }
    function look() {
        if (!Motion.on) return;
        const now = Array.from(list.contentItem.children).filter(c => c.modelData !== undefined);
        for (const c of now) if (!had.includes(c)) c.transform = Array.from(c.transform).concat(one.createObject(c, { of: c }));
        had = now;
    }
    property var one: Component {
        Translate {
            id: t
            required property Item of
            readonly property real pos: of.y - g.list.originY
            property real last: 0
            property bool placed: false
            onPosChanged: { const d = last - pos; last = pos; if (placed && g.soon() && Math.abs(d) > 0.5 && Math.abs(d) < 1200) { y += d; slide.restart() } }
            property var slide: NumberAnimation { target: t; property: "y"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint }
            property var fade: NumberAnimation { target: t.of; property: "opacity"; from: 0; to: 1; duration: Motion.quick }
            Component.onCompleted: { last = pos; if (g.soon()) fade.start(); Qt.callLater(() => placed = true) }
        }
    }
    property var watch: Connections { target: g.list.contentItem; function onChildrenChanged() { g.look() } }
    property var turned: Connections { target: Motion; function onOnChanged() { g.look() } }
    Component.onCompleted: look()
}
