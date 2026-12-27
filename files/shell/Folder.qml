import QtQuick

// One folder on the map. World.qml puts it where it belongs on every frame.
Rectangle {
    id: f
    property var node: null
    property color hue: Look.accent
    property int depth: 0
    property real age: 1             // 1 is today, less is older
    property bool sel: false
    property bool hot: false         // the AI found it
    property bool dim: false         // not from the day that's picked
    opacity: dim ? 0.22 : 1
    Behavior on opacity { NumberAnimation { duration: 160 } }
    property bool fresh: false
    property int crumbs: 0           // the pill in the corner, which a name shouldn't run under
    readonly property bool far: width < 230          // the name in the middle, like a country's
    antialiasing: true
    radius: Math.min(width * 0.045, 34)
    color: Look.mix(Look.bg, hue, (Look.dark ? 0.10 : 0.12) + Math.min(depth, 5) * 0.028)
    border.width: sel ? 2.5 : width > 40 ? 1 : 0
    border.color: sel ? Look.accent : Look.alpha(hue, hover.hovered ? 0.7 : 0.28)
    HoverHandler { id: hover; enabled: f.visible }

    Loader {
        active: f.width > 46
        anchors.fill: parent
        sourceComponent: Item {
            Label {
                id: name
                visible: !(f.y + y < 54 && f.y + y + height > 10 && f.x + x < f.crumbs)
                x: f.far ? (f.width - width) / 2 : f.width * 0.065
                y: f.far ? (f.height - height) / 2 - (count.visible ? count.height / 2 : 0) : Math.max(1, (f.width * 0.062 - height) / 2)
                room: f.width * (f.far ? 0.9 : 0.7)
                size: f.far ? Math.max(9, Math.min(20, f.width / 8.5)) : Math.max(11, Math.min(30, f.width * 0.028))
                text: f.node?.name ?? ""
                color: Look.mix(Look.bg, Look.mix(Look.text, f.hue, f.far ? 0.35 : 0.2), 0.45 + 0.55 * f.age)
                font.weight: Font.DemiBold
            }
            Label {
                id: count
                visible: f.width > 120 && (f.node?.count ?? -1) >= 0
                x: f.far ? (f.width - width) / 2 : f.width * 0.935 - width
                y: f.far ? name.y + name.height : name.y + (name.height - height) / 2
                size: Math.max(9, name.size * 0.6)
                text: f.node?.error === "closed" ? "Can't look inside" : (f.node?.count ?? 0) === 0 ? "Empty" : Number(f.node?.count ?? 0).toLocaleString(Qt.locale("en_US"), "f", 0) + (f.node?.more && f.node.full && !f.far ? ", the newest " + (f.node?.kids?.length ?? 0) + " shown" : "")
                color: Look.alpha(Look.subtext, 0.4 + 0.35 * f.age)
            }
        }
    }
    Loader { active: f.fresh || f.hot; anchors { fill: parent; margins: -4 } sourceComponent: Ring { round: f.radius + 4 } }
}
