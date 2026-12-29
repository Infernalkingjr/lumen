import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import ".."

// The line that's being sung, over every window. The mouse goes right through it.
Scope {
    LazyLoader {
        active: Lyrics.follow && Lyrics.lines.length > 0 && Lyrics.timed && Play.playing && !Lyrics.karaoke && !Sys.locked
        PanelWindow {
            id: win
            screen: Lumen.focusedScreen()
            readonly property string place: Extras.opt("floatlyrics", "place")
            readonly property int px: ({ small: 20, normal: 28, big: 42 })[Extras.opt("floatlyrics", "size")]
            anchors { bottom: place === "bottom"; top: place === "top"; left: true; right: true }
            margins { bottom: 70; top: 70 }
            implicitHeight: px * 5; color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-lyrics"
            mask: Region {}
            // light words with a dark edge can be read on anything
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } spacing: win.px * 0.3
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "black"; shadowOpacity: 0.9; shadowBlur: 0.7; blurMax: 20; shadowVerticalOffset: 1 }
                Label {
                    id: line
                    property string words: Lyrics.line
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; color: "white"; wrapMode: Text.Wrap; maximumLineCount: 2; leftPadding: 60; rightPadding: 60
                    font.family: Theme.big; font.pixelSize: win.px; font.weight: Font.Bold
                    onWordsChanged: if (Theme.ms(1)) swap.restart(); else text = words
                    Component.onCompleted: text = words
                    SequentialAnimation { id: swap; NumberAnimation { target: line; property: "opacity"; to: 0; duration: 90 } ScriptAction { script: line.text = line.words } NumberAnimation { target: line; property: "opacity"; to: 1; duration: 140 } }
                }
                Label {
                    visible: Extras.opt("floatlyrics", "next"); width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Qt.rgba(1, 1, 1, 0.62); leftPadding: 60; rightPadding: 60
                    text: Lyrics.lines[Lyrics.now + 1]?.text ?? ""; font.family: Theme.big; font.pixelSize: win.px * 0.62; font.weight: Font.DemiBold
                }
            }
        }
    }
}
