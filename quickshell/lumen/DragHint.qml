import QtQuick
import Quickshell
import Quickshell.Wayland

// What letting go of a dragged window would do, drawn over the screen. See Drags.qml
Variants {
    model: Quickshell.screens.filter(s => s.name === Drags.over?.screen || s.name === Drags.over?.from)
    PanelWindow {
        id: win
        required property var modelData
        readonly property var o: Drags.over
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"; exclusionMode: ExclusionMode.Ignore; mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-moment"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        component Spot: Rectangle {
            property bool lit: false
            radius: Theme.r(18); color: Theme.alpha(Theme.accent, lit ? 0.3 : 0.1); border.width: lit ? 3 : 1.5; border.color: Theme.alpha(Theme.accent, lit ? 1 : 0.45)
            Behavior on color { ColorAnimation { duration: Theme.ms(110) } }
            NumberAnimation on opacity { from: 0; to: 1; duration: Theme.ms(120) }
        }
        component Sign: Rectangle {
            property string icon
            property string text
            anchors.centerIn: parent; width: row.implicitWidth + 32; height: 42; radius: Theme.r(21); color: Theme.ground
            Row { id: row; anchors.centerIn: parent; spacing: 9; Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.icon; size: 20; filled: true; color: Theme.accent } Label { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.text; font.weight: Font.DemiBold } }
        }
        Repeater {
            model: win.o?.kind === "zones" && win.o.screen === win.modelData.name ? win.o.boxes.length : 0
            Spot { required property int index; readonly property var b: win.o?.boxes[index] ?? [0, 0, 0, 0]; x: b[0]; y: b[1]; width: b[2]; height: b[3]; lit: win.o?.at === index }
        }
        // the row of tabs it would get
        Spot {
            readonly property var b: win.o?.boxes[0] ?? [0, 0, 0, 0]
            visible: win.o?.kind === "tabs" && win.o.screen === win.modelData.name
            x: b[0]; y: b[1]; width: b[2]; height: Math.min(110, b[3] * 0.3); lit: true
            Sign { icon: "tab_group"; text: "Tabs" }
        }
        Spot {
            readonly property var b: win.o?.source ?? [0, 0, 0, 0]
            visible: win.o?.kind === "swap" && win.o.from === win.modelData.name
            x: b[0]; y: b[1]; width: b[2]; height: b[3]
        }
        Spot {
            readonly property var b: win.o?.boxes[0] ?? [0, 0, 0, 0]
            visible: win.o?.kind === "swap" && win.o.boxes.length > 0 && win.o.screen === win.modelData.name
            x: b[0]; y: b[1]; width: b[2]; height: b[3]; lit: true
            Behavior on x { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } } Behavior on y { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } } Behavior on height { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
            Sign { icon: "swap_horiz"; text: "Swap" }
        }
    }
}
