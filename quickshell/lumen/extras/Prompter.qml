import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// What you want to say, rolling by under the camera. The words are in ~/.config/lumen/prompter.json, for you only
Scope {
    id: root
    property string words: ""
    property bool rolling: false     // it's on the screen
    property bool paused: false
    Secret { id: file; name: "prompter"; onRead: j => { const v = JSON.parse(j); if (typeof v?.text === "string") root.words = v.text } }
    function start() { if (!words.trim()) return; paused = false; rolling = true; Extras.shut("prompter") }
    Connections { target: Extras; function onAct(id, what) { if (id === "prompter") { if (root.rolling) root.rolling = false; else if (root.words.trim()) root.start(); else Extras.open("prompter") } } }
    LazyLoader {
        active: Extras.windows.includes("prompter")
        ExtraWindow {
            extra: "prompter"; title: "Teleprompter"; implicitWidth: 640; implicitHeight: 560
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: "Teleprompter"; about: "Rolls by at the top of the screen, so you look at the camera"; PillButton { icon: "play_arrow"; text: "Start"; primary: true; enabled: root.words.trim() !== ""; onClicked: root.start() } }
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(16); color: Theme.alpha(Theme.text, 0.06)
                    Flickable {
                        id: fl
                        anchors { fill: parent; margins: 16 } clip: true; contentHeight: box.height; boundsBehavior: Flickable.StopAtBounds
                        TextEdit {
                            id: box
                            width: fl.width; height: Math.max(implicitHeight, fl.height); wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(15); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                            Component.onCompleted: { text = root.words; forceActiveFocus() }
                            onTextChanged: if (text !== root.words && activeFocus) { root.words = text.slice(0, 60000); file.keep({ text: root.words }) }
                            onCursorRectangleChanged: { const r = cursorRectangle; if (fl.contentY > r.y) fl.contentY = r.y; else if (fl.contentY + fl.height < r.y + r.height) fl.contentY = r.y + r.height - fl.height }
                            Label { visible: !box.text; text: "Write or paste what you want to say"; color: Theme.muted; font.pixelSize: Theme.px(15) }
                        }
                    }
                }
                Label { text: root.words.trim() ? "About " + Math.max(1, Math.round(root.words.trim().split(/\s+/).length / Extras.opt("prompter", "speed"))) + " min" : ""; color: Theme.subtext; font.pixelSize: Theme.px(12) }
            }
        }
    }
    LazyLoader {
        active: root.rolling
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            anchors.top: true
            implicitWidth: Math.min(760, (screen?.width ?? 800) - 40); implicitHeight: 250
            margins.top: 46
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-prompter"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            Rectangle {
                anchors.fill: parent; radius: Theme.r(26); color: Theme.alpha(Theme.ground, 0.9); clip: true; border.width: 1; border.color: Theme.alpha(Theme.text, 0.1)
                HoverHandler { id: hov }
                Item {
                    anchors { fill: parent; margins: 26 } clip: true
                    transform: Scale { origin.x: (win.width - 52) / 2; xScale: Extras.opt("prompter", "mirror") ? -1 : 1 }
                    Text {
                        id: roll
                        width: parent.width; y: 60; text: root.words; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: Theme.text; font.family: Theme.font; font.weight: Font.DemiBold; font.pixelSize: Extras.opt("prompter", "size"); lineHeight: 1.25; horizontalAlignment: Text.AlignHCenter
                        // so many words a minute, over its whole height
                        readonly property real speed: implicitHeight / Math.max(1, root.words.trim().split(/\s+/).length) * Extras.opt("prompter", "speed") / 60
                    }
                    FrameAnimation { running: !root.paused && !Sys.locked; onTriggered: { roll.y -= roll.speed * Math.min(0.1, frameTime); if (roll.y < -roll.implicitHeight) root.rolling = false } }
                }
                // where to read
                Rectangle { x: 10; y: 88; width: 5; height: Extras.opt("prompter", "size") * 1.1; radius: 2.5; color: Theme.accent }
                Rectangle { visible: opacity > 0; opacity: 0.95; anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: hov.hovered ? 54 : 0; radius: Theme.r(26); color: Theme.ground; clip: true
                    RowLayout {
                        anchors.centerIn: parent; spacing: 8
                        PillButton { implicitHeight: 32; icon: "replay"; onClicked: roll.y = 60 }
                        PillButton { implicitHeight: 32; primary: true; icon: root.paused ? "play_arrow" : "pause"; text: root.paused ? "Go on" : "Wait"; onClicked: root.paused = !root.paused }
                        PillButton { implicitHeight: 32; icon: "remove"; onClicked: Extras.set("prompter", "speed", Math.max(60, Extras.opt("prompter", "speed") - 10)) }
                        Label { text: Extras.opt("prompter", "speed") + " words a minute"; font.pixelSize: Theme.px(12) }
                        PillButton { implicitHeight: 32; icon: "add"; onClicked: Extras.set("prompter", "speed", Math.min(260, Extras.opt("prompter", "speed") + 10)) }
                        PillButton { implicitHeight: 32; icon: "close"; onClicked: root.rolling = false }
                    }
                }
                WheelHandler { onWheel: e => roll.y = Math.min(60, roll.y + e.angleDelta.y / 3) }
            }
        }
    }
}
