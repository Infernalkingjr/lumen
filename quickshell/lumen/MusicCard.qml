import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// What's playing: the cover, a bar to skip around with, buttons, and the words.
Rectangle {
    id: card
    property var player: null
    readonly property real length: player?.lengthSupported ? player.length : 0
    property real at: 0
    property bool sleepy: false      // the sleep timer's choices are open
    property bool queued: false      // what's next is open
    readonly property bool hums: player !== null && player === Play.hum
    readonly property bool real_: length > 0 && length < 86400
    implicitHeight: in_.implicitHeight + 22
    radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.06); clip: true
    function mm(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    function fetchWords() { if (Lyrics.shown && player) Lyrics.ask(player.trackTitle ?? "", player.trackArtist ?? "", length) }
    readonly property string title: player?.trackTitle ?? ""
    onTitleChanged: if (Lyrics.shown) asking.restart()
    Component.onCompleted: fetchWords()
    Timer { id: asking; interval: 400; onTriggered: card.fetchWords() }     // the artist comes a moment after the title
    Timer { interval: Lyrics.shown ? 250 : 500; repeat: true; triggeredOnStart: true; running: card.player !== null; onTriggered: if (!seek.pressed) card.at = card.player?.position ?? 0 }

    ClippingRectangle {
        anchors.fill: parent; radius: card.radius; color: "transparent"
        Image { anchors.fill: parent; source: card.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 720; opacity: 0.18 }
    }
    Dress { kind: "note"; fill: card.color }
    ColumnLayout {
        id: in_
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11 }
        spacing: 8
        RowLayout {
            spacing: 12
            ClippingRectangle {
                implicitWidth: 56; implicitHeight: 56; radius: Theme.r(12); color: Theme.alpha(Theme.accent, 0.2)
                Image { anchors.fill: parent; source: card.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 176 }
                Icon { anchors.centerIn: parent; name: "music_note"; visible: !(card.player?.trackArtUrl); color: Theme.accent }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                Label { text: card.title || "Nothing playing"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label { text: card.player?.trackArtist ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
            }
            Wave { on: card.player?.isPlaying ?? false; bars: 9; tall: 30; Layout.preferredHeight: 30; Layout.rightMargin: 4 }
        }
        Item {
            visible: card.real_
            Layout.fillWidth: true; implicitHeight: 14
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: seek.containsMouse || seek.pressed ? 7 : 5; radius: Theme.r(height / 2); color: Theme.alpha(Theme.text, 0.14)
                Rectangle { width: parent.width * Math.min(1, card.at / card.length); height: parent.height; radius: parent.radius; color: Theme.accent }
            }
            MouseArea {
                id: seek
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: card.player?.canSeek ?? false
                function go(x) { card.at = Math.max(0, Math.min(1, x / width)) * card.length }
                onPressed: e => go(e.x)
                onPositionChanged: e => { if (pressed) go(e.x) }
                onReleased: card.player.position = card.at
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Label { visible: card.real_; text: card.mm(card.at) + " / " + card.mm(card.length); color: Theme.subtext; font.pixelSize: Theme.px(11); font.features: { "tnum": 1 } }
            Item { Layout.fillWidth: true }
            PillButton { visible: Extras.on("sleeptimer") && Winddown.on; implicitHeight: 28; icon: "bedtime"; text: visible ? Winddown.left : ""; onClicked: Winddown.stop() }
            IconButton { visible: Extras.on("sleeptimer") && !Winddown.on; icon: "bedtime"; active: card.sleepy; onClicked: card.sleepy = !card.sleepy }
            IconButton { visible: Extras.on("heart") && card.hums && UpNext.can; icon: "favorite"; filled: UpNext.liked; iconColor: UpNext.liked ? Theme.accent : Theme.text; onClicked: UpNext.heart() }
            IconButton { visible: Extras.on("upnext") && card.hums; icon: "queue_music"; active: card.queued; onClicked: card.queued = !card.queued }
            IconButton { icon: "lyrics"; active: Lyrics.shown; onClicked: { Lyrics.shown = !Lyrics.shown; card.fetchWords() } }
            IconButton { icon: "skip_previous"; onClicked: card.player.previous() }
            IconButton { icon: card.player?.isPlaying ? "pause" : "play_arrow"; active: true; onClicked: card.player.togglePlaying() }
            IconButton { icon: "skip_next"; onClicked: card.player.next() }
        }
        // the sleep timer
        RowLayout {
            visible: card.sleepy && Extras.on("sleeptimer")
            Layout.fillWidth: true; spacing: 5
            Label { text: "Stop after"; color: Theme.subtext; font.pixelSize: Theme.px(11); Layout.fillWidth: true; Layout.leftMargin: 2 }
            Repeater { model: [15, 30, 60, 0]; PillButton { required property int modelData; implicitHeight: 28; text: modelData ? modelData + "m" : "Song"; onClicked: { Winddown.start(modelData); card.sleepy = false } } }
        }
        Loader { active: card.queued && card.hums && Extras.on("upnext"); visible: active; Layout.fillWidth: true; sourceComponent: Component { UpNextList {} } }
        ListView {
            id: words
            visible: Lyrics.shown
            readonly property int now: Lyrics.timed ? Lyrics.at(card.at) : -1
            Layout.fillWidth: true; implicitHeight: 150; clip: true; spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: Lyrics.lines
            preferredHighlightBegin: 54; preferredHighlightEnd: 80
            highlightRangeMode: Lyrics.timed ? ListView.ApplyRange : ListView.NoHighlightRange
            highlightMoveDuration: Theme.ms(350); highlightMoveVelocity: -1; highlightFollowsCurrentItem: true
            currentIndex: now
            delegate: Label {
                required property var modelData
                required property int index
                width: ListView.view.width; wrapMode: Text.Wrap
                text: modelData.text || "♪"
                font.pixelSize: Theme.px(14); font.weight: index === words.now ? Font.Bold : Font.Medium
                color: index === words.now ? Theme.text : Theme.alpha(Theme.text, Lyrics.timed ? 0.35 : 0.8)
                Behavior on color { ColorAnimation { duration: Theme.ms(200) } }
                MouseArea { anchors.fill: parent; enabled: Lyrics.timed && (card.player?.canSeek ?? false); cursorShape: Qt.PointingHandCursor; onClicked: { card.player.position = parent.modelData.at; card.at = parent.modelData.at } }
            }
            Label { anchors.centerIn: parent; visible: Lyrics.note !== ""; text: Lyrics.note; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
    }
}
