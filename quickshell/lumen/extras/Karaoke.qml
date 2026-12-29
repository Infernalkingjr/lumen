import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import ".."

// The words over the whole screen, with the cover behind them. Click a line to go there, Space to pause, Escape to close.
PanelWindow {
    id: win
    screen: Lumen.focusedScreen()
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore; color: "black"
    WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-karaoke"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    Component.onCompleted: Lyrics.karaoke = true
    Component.onDestruction: Lyrics.karaoke = false
    readonly property int px: Math.round(height * 0.052)
    Image { id: art; anchors.fill: parent; source: Play.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 320; visible: false; asynchronous: true }
    MultiEffect { anchors.fill: parent; source: art; visible: art.status === Image.Ready; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.5; autoPaddingEnabled: false; brightness: -0.18; saturation: 0.2 }
    Rectangle { anchors.fill: parent; color: art.status === Image.Ready ? "#66000000" : Theme.mix(Theme.bg, "#000000", 0.4) }
    FocusScope {
        anchors.fill: parent; focus: true
        Keys.onEscapePressed: Extras.shut("karaoke")
        Keys.onSpacePressed: Play.toggle()
        Keys.onRightPressed: Play.next()
        Keys.onLeftPressed: Play.previous()
        ListView {
            id: list
            anchors { fill: parent; leftMargin: parent.width * 0.1; rightMargin: parent.width * 0.1 }
            model: Lyrics.lines; spacing: win.px * 0.5; clip: false
            preferredHighlightBegin: height * 0.4; preferredHighlightEnd: height * 0.4 + win.px
            highlightRangeMode: Lyrics.timed ? ListView.StrictlyEnforceRange : ListView.NoHighlightRange
            highlightMoveDuration: Theme.ms(450); highlightMoveVelocity: -1
            header: Item { width: 1; height: Lyrics.timed ? 0 : list.height * 0.2 }
            footer: Item { width: 1; height: Lyrics.timed ? 0 : list.height * 0.3 }
            currentIndex: Lyrics.timed ? Math.max(0, Lyrics.now) : -1
            delegate: Label {
                required property var modelData
                required property int index
                readonly property bool on: !Lyrics.timed || index === Lyrics.now
                width: ListView.view.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: modelData.text || "♪"; color: "white"; font.family: Theme.big; font.pixelSize: win.px; font.weight: Font.Bold
                opacity: on ? 1 : over.containsMouse ? 0.7 : 0.32; scale: on ? 1 : 0.86
                Behavior on opacity { NumberAnimation { duration: Theme.ms(300) } }
                Behavior on scale { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; enabled: Lyrics.timed && (Play.player?.canSeek ?? false); cursorShape: Qt.PointingHandCursor; onClicked: Lyrics.jump(parent.index) }
            }
        }
        // the lines fade away at the edges
        Rectangle { width: parent.width; height: parent.height * 0.16; gradient: Gradient { GradientStop { position: 0; color: "#b0000000" } GradientStop { position: 1; color: "#00000000" } } }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * 0.2; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#d0000000" } } }
        Label { anchors.centerIn: parent; visible: text !== ""; text: Play.has ? Lyrics.note : "Play a song first"; color: "white"; font.family: Theme.big; font.pixelSize: win.px * 0.6 }
        Label { anchors { bottom: parent.bottom; bottomMargin: 40; horizontalCenter: parent.horizontalCenter } visible: Play.has; text: Play.title + (Play.artist ? "  ·  " + Play.artist : ""); color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: Theme.px(16); font.weight: Font.DemiBold }
        IconButton { anchors { top: parent.top; right: parent.right; margins: 24 } icon: "close"; iconColor: "white"; implicitWidth: 40; implicitHeight: 40; onClicked: Extras.shut("karaoke") }
    }
}
