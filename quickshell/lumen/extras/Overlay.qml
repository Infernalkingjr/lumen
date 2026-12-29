import QtQuick
import Quickshell
import Quickshell.Wayland

// Something that's drawn over everything for a moment and can't be clicked
PanelWindow {
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"; exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-moment"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
}
