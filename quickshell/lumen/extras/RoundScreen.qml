import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."

// Round corners for every screen: four tiny windows each, so nothing big has to be drawn over everything
Scope {
    id: root
    readonly property int size: Extras.opt("roundscreen", "size")
    readonly property color ink: Extras.opt("roundscreen", "black") ? "#000000" : Theme.ground
    Variants {
        model: Quickshell.screens
        Scope {
            id: scr
            required property var modelData
            Variants {
                model: [[true, true], [true, false], [false, true], [false, false]]      // [top, left]
                PanelWindow {
                    id: w
                    required property var modelData
                    screen: scr.modelData
                    anchors { top: modelData[0]; bottom: !modelData[0]; left: modelData[1]; right: !modelData[1] }
                    implicitWidth: root.size; implicitHeight: root.size
                    exclusionMode: ExclusionMode.Ignore; color: "transparent"; mask: Region {}
                    WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "lumen-corner"
                    Shape {
                        width: root.size; height: root.size; preferredRendererType: Shape.CurveRenderer
                        transform: Scale { origin.x: root.size / 2; origin.y: root.size / 2; xScale: w.modelData[1] ? 1 : -1; yScale: w.modelData[0] ? 1 : -1 }
                        ShapePath {
                            strokeWidth: -1; fillColor: root.ink; startX: 0; startY: 0
                            PathLine { x: root.size; y: 0 }
                            PathArc { x: 0; y: root.size; radiusX: root.size; radiusY: root.size; direction: PathArc.Counterclockwise }
                            PathLine { x: 0; y: 0 }
                        }
                    }
                }
            }
        }
    }
}
