import QtQuick
import QtQuick.Shapes

// An extra: the battery as the island's outline, as long as there's charge. In a file of its own, because an older Qt
// can't draw a part of a line (PathTrim), and then only this is missing.
Shape {
    id: b
    property bool attached           // from the edge down one side, along, and up the other. Else all the way round, from the top
    property real corner
    property real flare
    property real value: Sys.batteryPct / 100
    property real start: 0           // where the lit part begins
    property color tint: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Sys.charging ? Theme.green : Theme.accent
    readonly property real w: width - 1
    readonly property real h: height - 1
    readonly property real f: Math.max(0.01, flare)
    readonly property real c: Math.max(0.01, Math.min(corner, attached ? height - flare : h / 2, width / 2))
    readonly property string hung: `M ${-f} 0 A ${f} ${f} 0 0 1 0 ${f} L 0 ${h - c} A ${c} ${c} 0 0 0 ${c} ${h} L ${w - c} ${h} A ${c} ${c} 0 0 0 ${w} ${h - c} L ${w} ${f} A ${f} ${f} 0 0 1 ${w + f} 0`
    readonly property string round: `M ${w / 2} 1 L ${w - c} 1 A ${c} ${c} 0 0 1 ${w} ${1 + c} L ${w} ${h - c} A ${c} ${c} 0 0 1 ${w - c} ${h} L ${1 + c} ${h} A ${c} ${c} 0 0 1 1 ${h - c} L 1 ${1 + c} A ${c} ${c} 0 0 1 ${1 + c} 1 Z`
    preferredRendererType: Shape.CurveRenderer
    component Way: ShapePath { strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: b.attached ? b.hung : b.round } }
    Way { strokeColor: Theme.alpha(Theme.text, 0.13) }
    Way { strokeColor: b.tint; trim.start: b.start; trim.end: Math.max(0.01, Math.min(1, b.value)) }
}
