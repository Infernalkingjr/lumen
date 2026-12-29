import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// The mouse in a corner of the screen does something. Windows that fill the screen are above it, so games are left alone.
Scope {
    id: root
    readonly property var list: ["topleft", "topright", "bottomleft", "bottomright"].filter(c => Extras.opt("corners", c) !== "")
    Variants {
        model: Quickshell.screens
        Scope {
            id: s
            required property var modelData
            Variants {
                model: root.list
                PanelWindow {
                    id: win
                    required property string modelData
                    screen: s.modelData
                    anchors { top: modelData.startsWith("top"); bottom: modelData.startsWith("bottom"); left: modelData.endsWith("left"); right: modelData.endsWith("right") }
                    implicitWidth: 3; implicitHeight: 3
                    exclusionMode: ExclusionMode.Ignore; color: "transparent"
                    WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "lumen-corner"
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: rest.restart(); onExited: { rest.stop(); win.done = false } }
                    property bool done: false        // once per visit
                    Timer { id: rest; interval: Extras.opt("corners", "wait"); onTriggered: if (!win.done) { win.done = true; Action.act(Extras.opt("corners", win.modelData)) } }
                }
            }
        }
    }
}
