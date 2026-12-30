import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// An alarm, a timer or a reminder goes across the whole screen. It takes no keys: whoever is typing goes on typing
Scope {
    id: root
    property var now: null           // { title, text, at }
    readonly property var sorts: /alarm|clock|timer|reminder|herinnering|wecker/i
    Connections {
        target: Notifs
        function onPopping(n) {
            const task = String(n.id).startsWith("todo"), own = Extras.opt("bigalarm", "urgent") && n.urgency === 2 && !n.always;
            if (task || own || root.sorts.test(n.appName ?? "") || /^reminder/i.test(n.summary ?? "")) { root.now = { title: String(n.summary ?? ""), text: String(n.body ?? "").replace(/<[^>]*>/g, ""), at: Date.now() }; gone.restart() }
        }
    }
    Timer { id: gone; interval: 120000; onTriggered: root.now = null }       // nobody's there. It's still in the control centre
    Variants {
        model: root.now ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { left: true; right: true }
            implicitHeight: Math.round(modelData.height * 0.34)
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-alarm"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            Rectangle {
                id: band
                width: parent.width; height: parent.height; color: Theme.accent
                scale: 1; transformOrigin: Item.Center
                NumberAnimation on height { from: 4; to: win.height; duration: Theme.ms(380); easing.type: Easing.OutExpo }
                y: (win.height - height) / 2; clip: true
                ColumnLayout {
                    anchors.centerIn: parent; width: parent.width * 0.8; spacing: 6
                    Label { text: Theme.time(new Date(root.now?.at ?? 0)); color: Theme.alpha(Theme.accentFg, 0.7); font.pixelSize: Theme.px(22); font.weight: Font.DemiBold; font.features: { "tnum": 1 }; Layout.alignment: Qt.AlignHCenter }
                    Label { text: root.now?.title ?? ""; textFormat: Text.PlainText; color: Theme.accentFg; font.family: Theme.big; font.pixelSize: Math.min(110, win.width / Math.max(10, (root.now?.title ?? "").length) * 1.5); font.weight: Font.Bold; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                    Label { visible: text !== ""; text: root.now?.text ?? ""; textFormat: Text.PlainText; color: Theme.accentFg; font.pixelSize: Theme.px(24); wrapMode: Text.Wrap; maximumLineCount: 2; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                }
                Label { anchors { bottom: parent.bottom; bottomMargin: 18; horizontalCenter: parent.horizontalCenter } text: "Click to close it"; color: Theme.alpha(Theme.accentFg, 0.6); font.pixelSize: Theme.px(12) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.now = null }
            }
        }
    }
}
