import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Quickshell
import Quickshell.Io
import ".."

// After a recording: cut it, make it small enough to send, or a GIF of it. What's made is a new file next to it.
Scope {
    id: root
    property real began: 0
    Connections {
        target: Sys
        function onRecordingChanged() {
            if (Sys.recording) { root.began = Math.floor(Date.now() / 1000) - Sys.recSeconds; return }
            if (Extras.opt("clipedit", "ask") && !finder.running) { finder.asked = false; finder.command = [Sys.helper, "new-video", "Recordings", String(root.began || Math.floor(Date.now() / 1000) - 5)]; finder.running = true }
        }
    }
    Connections { target: Extras; function onAct(id, what) { if (id === "clipedit" && !finder.running) { finder.asked = true; finder.command = [Sys.helper, "new-video", "Recordings", "0"]; finder.running = true } } }
    Process {
        id: finder
        property bool asked
        stdout: StdioCollector { id: found }
        onExited: {
            const f = found.text.trim(); if (!f.startsWith("/")) { if (asked) Action.show("content_cut", "No recordings yet"); return }
            if (asked) { Jobs.editing = f; return }
            Apps.show("clip", { title: "Recording saved", text: Jobs.name(f), icon: "movie", seconds: 30, open: true, actions: [{ id: "cut", label: "Cut" }, { id: "folder", label: "Folder" }] },
                      a => { Apps.hide("clip"); if (a === "folder") Jobs.folder(f); else Jobs.editing = f });
        }
    }
    LazyLoader {
        active: Jobs.editing !== ""
        ExtraWindow {
            id: win
            title: "Cut a video"; implicitWidth: 760; implicitHeight: 590
            onClosed: win.shut()
            function shut() { player.stop(); Jobs.editing = "" }
            property string file
            property var info: null
            property string problem: ""
            property real from: 0
            property real to: 0
            readonly property bool part: info !== null && (from > 0.05 || to < info.length - 0.05)
            Component.onCompleted: { file = Jobs.editing; look.running = true }
            Process {
                id: look
                command: [Jobs.tool, "info", win.file]
                stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (j.error) win.problem = j.error; else { win.info = j; win.to = j.length } } catch (e) { win.problem = "That video can't be read" } } }
            }
            function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") + "." + Math.floor(s * 10 % 10) }
            function size(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : (n / 1e6).toFixed(1) + " MB" }
            function seek(s) { player.pause(); player.position = Math.round(s * 1000) }
            function make(what, more) { const cut = win.part ? [win.from.toFixed(2), win.to.toFixed(2)] : []; Jobs.run([what, win.file, ...more, ...cut], { trim: "Cutting it", fit: "Making it smaller", gif: "Making a GIF" }[what], what === "gif" ? "gif_box" : what === "fit" ? "compress" : "content_cut", l => Shelf.add(l.map(Shelf.url))); win.shut() }
            MediaPlayer {
                id: player
                source: win.info ? Shelf.url(win.file) : ""        // only once lumen-files said it is a video: a playlist called .mp4 could open addresses
                videoOutput: out; audioOutput: AudioOutput {}
                property bool woke: false        // it stays black until it's played, so that's what it does until the first picture is there
                onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && !woke) { audioOutput.muted = true; play() }
                onPositionChanged: if (playbackState === MediaPlayer.PlayingState && position / 1000 >= win.to) { pause(); position = Math.round(win.to * 1000) }
            }
            Connections { target: out.videoSink; function onVideoFrameChanged() { if (player.woke) return; player.woke = true; player.pause(); player.position = 0; player.audioOutput.muted = false } }
            ColumnLayout {
                anchors.fill: parent; spacing: 12; focus: true
                Keys.onEscapePressed: win.shut()
                Keys.onSpacePressed: win.flip()
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.r(16); color: "black"; clip: true
                    VideoOutput { id: out; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit }
                    Label { anchors.centerIn: parent; visible: win.problem !== ""; text: win.problem; color: "white" }
                    MouseArea { anchors.fill: parent; onClicked: win.flip() }
                    Icon { anchors.centerIn: parent; visible: win.info !== null && player.playbackState !== MediaPlayer.PlayingState; name: "play_arrow"; size: 56; filled: true; color: "white"; style: Text.Outline; styleColor: "#66000000" }
                }
                // the whole length, with a handle at both ends of what stays
                Item {
                    id: line
                    visible: win.info !== null
                    Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 8; implicitHeight: 44
                    readonly property real long: win.info?.length ?? 1
                    function x_(s) { return s / long * width }
                    Rectangle { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: 34; radius: Theme.r(10); color: Theme.alpha(Theme.text, 0.08) }
                    MouseArea { anchors.fill: parent; onPressed: e => go(e.x); onPositionChanged: e => go(e.x); function go(x) { win.seek(Math.max(0, Math.min(line.long, x / width * line.long))) } }
                    Rectangle { x: line.x_(win.from); width: line.x_(win.to) - x; anchors.verticalCenter: parent.verticalCenter; height: 34; radius: Theme.r(10); color: Theme.alpha(Theme.accent, 0.25); border.width: 2; border.color: Theme.accent }
                    Rectangle { x: line.x_(player.position / 1000) - 1; width: 2; height: 44; radius: 1; color: Theme.text }
                    component Handle: Rectangle {
                        id: h
                        property bool first
                        x: line.x_(first ? win.from : win.to) - width / 2; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 40; radius: Theme.r(6); color: Theme.accent
                        Rectangle { anchors.centerIn: parent; width: 2; height: 14; radius: 1; color: Theme.accentFg }
                        MouseArea {
                            anchors { fill: parent; margins: -8 } cursorShape: Qt.SizeHorCursor; preventStealing: true
                            onPositionChanged: e => {
                                if (!pressed) return;
                                const s = mapToItem(line, e.x, 0).x / line.width * line.long;
                                if (h.first) win.from = Math.max(0, Math.min(win.to - 0.5, s)); else win.to = Math.min(line.long, Math.max(win.from + 0.5, s));
                                win.seek(h.first ? win.from : win.to);
                            }
                        }
                    }
                    Handle { first: true }
                    Handle { first: false }
                }
                RowLayout {
                    visible: win.info !== null
                    Layout.fillWidth: true; spacing: 8
                    ColumnLayout {
                        spacing: 0; Layout.fillWidth: true
                        Label { text: win.part ? win.clock(win.from) + " to " + win.clock(win.to) + ", " + win.clock(win.to - win.from) + " long" : win.clock(win.to) + " long"; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; Layout.fillWidth: true }
                        Label { Layout.fillWidth: true; text: win.size(win.info?.size ?? 0) + ", " + (win.info?.width ?? 0) + " × " + (win.info?.height ?? 0); color: Theme.subtext; font.pixelSize: Theme.px(11) }
                    }
                    Label { text: "Fit in"; color: Theme.subtext }
                    Repeater { model: [8, 10, 25, 50]; PillButton { required property int modelData; text: modelData + " MB"; visible: (win.info?.size ?? 0) > modelData * 1e6; onClicked: win.make("fit", [String(modelData)]) } }
                    PillButton { text: win.to - win.from > 30 ? "GIF, 30 s" : "GIF"; icon: "gif_box"; onClicked: win.make("gif", []) }
                    PillButton { text: "Cut"; icon: "content_cut"; primary: true; enabled: win.part; onClicked: win.make("trim", []) }
                }
            }
            function flip() { if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else { if (player.position / 1000 >= win.to - 0.1 || player.position / 1000 < win.from) player.position = Math.round(win.from * 1000); player.play() } }
        }
    }
}
