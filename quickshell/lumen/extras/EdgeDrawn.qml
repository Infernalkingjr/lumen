import QtQuick
import QtQuick.Shapes
import ".."
import "styles.js" as Styles

// By hand: lines that miss each other at the corners, and a crayon for what's on
Item {
    id: e
    property var d
    readonly property string kind: d?.kind ?? ""
    readonly property bool on: d?.on ?? false
    readonly property int seed: Math.round((mapToItem(null, 0, 0).x + mapToItem(null, 0, 0).y * 3) / 8) % 50 + kind.length      // each its own, and it stays that way
    readonly property real w: Math.round(width)
    readonly property real h: Math.round(height)
    component Line: ShapePath { strokeColor: Theme.text; strokeWidth: 1.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin }
    // pressed flat under the crayon's lines, so words on it can be read
    Rectangle { visible: e.on && ["button", "tile"].includes(e.kind) || e.kind === "slider"; x: 3; y: 3; width: (e.kind === "slider" ? Math.max(34, e.w * (e.d?.value ?? 0)) : e.w) - 6; height: e.h - 6; radius: 5; color: Theme.alpha(e.d?.tone ?? Theme.accent, 0.82) }
    Shape {
        visible: e.on && ["button", "tile"].includes(e.kind) || e.kind === "slider"
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        Line { strokeColor: e.d?.tone ?? Theme.accent; strokeWidth: 4; PathSvg { path: Styles.hatch(e.kind === "slider" ? Math.max(34, Math.round(e.w * (e.d?.value ?? 0))) : e.w, e.h, e.seed, 4.9) } }
    }
    Shape {
        visible: ["button", "tile", "row", "card", "note", "slider"].includes(e.kind)
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        Line { strokeWidth: e.kind === "card" ? 2 : 1.5; strokeColor: e.kind === "row" || e.kind === "note" ? Theme.muted : Theme.text; PathSvg { path: Styles.box(e.w, e.h, e.seed, e.kind === "button" ? 1.2 : 1.6, e.kind === "button" ? 2 : 4) } }
    }
    // a second go with the pen
    Shape { visible: e.kind === "card"; anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; Line { strokeWidth: 1; strokeColor: Theme.muted; PathSvg { path: Styles.box(e.w, e.h, e.seed + 7, 2.6, 6) } } }
    // a switch: a ring, with a tick in it
    Shape {
        visible: e.kind === "switch"; anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        Line { strokeWidth: 1.6; PathSvg { path: "M30 3C22 0 11 4 11 12C11 21 22 24 29 21C37 17 36 4 25 2" } }
        Line { strokeWidth: e.on ? 3.4 : 0.01; strokeColor: e.on ? Theme.accent : "transparent"; PathSvg { path: "M15 11C18 13 20 16 21 18C24 11 30 4 37 0" } }
    }
    Shape { visible: e.kind === "round"; anchors.centerIn: parent; width: 32; height: 32; scale: e.w / 32; preferredRendererType: Shape.CurveRenderer
            Line { strokeWidth: 5; strokeColor: Theme.accent; PathSvg { path: "M8 8L6 14M15 4L5 20M21 4L8 25M26 6L13 28M28 11L18 28M28 19L24 25" } }
            Line { PathSvg { path: "M18 1C8 0 1 8 2 17C3 27 12 32 20 30C29 28 33 18 30 10C27 3 21 1 14 3" } } }
}
