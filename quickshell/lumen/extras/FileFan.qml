import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "../AnswerRules.js" as Answers
import "ToolRules.js" as Rules

// Hold a key and the files you used last fan out from the island. Move to one and let go
Scope {
    id: root
    property var files: []
    property bool open: false
    property int on: 0
    property double since: 0
    HotKey { extra: "filefan"; name: "Recent files"; onDown: if (root.open) root.open = false; else if (!look.running) { root.since = Date.now(); root.held = true; look.running = true } onUp: { root.held = false; if (root.open && Date.now() - root.since > 350) root.pick(root.on) } }
    property bool held: false
    Process { id: look; command: [LaunchMore.tool, "recents"]; stdout: StdioCollector { onStreamFinished: { let j = null; try { j = JSON.parse(text) } catch (e) {} root.files = (j?.list ?? []).slice(0, 9); if (!root.files.length) { Action.show("history", "No files used lately"); return } root.on = -1; root.open = true } } }
    function pick(i) { open = false; if (i >= 0 && files[i]) Quickshell.execDetached(["xdg-open", files[i].path]) }
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "#30000000"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-filefan"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            MouseArea {
                anchors.fill: parent; hoverEnabled: true; focus: true
                Keys.onEscapePressed: root.open = false
                Keys.onDownPressed: root.on = Math.min(root.files.length - 1, root.on + 1)
                Keys.onUpPressed: root.on = Math.max(0, root.on - 1)
                Keys.onReturnPressed: root.pick(root.on)
                // the cards are turned, so the further right, the lower they are
                onPositionChanged: e => { root.on = root.files.findIndex((f, i) => { const x = e.x - (win.width / 2 - 150 + i * i * 3.4), y = e.y - (101 + i * 62) - x * Math.tan(i * 1.5 * Math.PI / 180); return Math.abs(y) < 31 && x > -120 && x < 500 }) }
                onClicked: root.pick(root.on)
            }
            Repeater {
                model: root.files
                Item {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool lit: root.on === index
                    readonly property string name: modelData.path.split("/").pop()
                    property real go: 0
                    Component.onCompleted: go = 1
                    Behavior on go { NumberAnimation { duration: Theme.ms(170 + card.index * 26); easing.type: Easing.OutCubic } }
                    // a hand of cards: each a bit further to the side, and turned a bit more
                    x: win.width / 2 - 150 + index * index * 3.4 * go; y: 20 + (54 + index * 62) * go; width: 380; height: 54
                    rotation: index * 1.5 * go; transformOrigin: Item.Left; opacity: go; scale: lit ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.ms(110) } }
                    Rectangle {
                        anchors.fill: parent; radius: Theme.r(17); color: card.lit ? Theme.accent : Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
                        Rectangle {
                            x: 9; y: 9; width: 36; height: 36; radius: Theme.r(9); clip: true; color: Theme.alpha(card.lit ? Theme.accentFg : Theme.accent, 0.18)
                            readonly property bool pic: /\.(png|jpe?g|webp)$/i.test(card.name)
                            Icon { visible: !parent.pic; anchors.centerIn: parent; name: Answers.fileIcon(card.name); size: 20; color: card.lit ? Theme.accentFg : Theme.accent }
                            Image { visible: parent.pic; anchors.fill: parent; source: parent.pic ? "file://" + card.modelData.path.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(72, 72) }
                        }
                        Column {
                            anchors { left: parent.left; leftMargin: 56; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            Label { width: parent.width; text: card.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; font.weight: Font.DemiBold; color: card.lit ? Theme.accentFg : Theme.text }
                            Label { width: parent.width; text: card.modelData.path.slice(0, -card.name.length - 1).replace(Lumen.home, "~") + ", " + Rules.ago(card.modelData.at + "Z", Date.now()); textFormat: Text.PlainText; elide: Text.ElideMiddle; font.pixelSize: Theme.px(11); color: card.lit ? Theme.alpha(Theme.accentFg, 0.75) : Theme.subtext }
                        }
                    }
                }
            }
        }
    }
}
