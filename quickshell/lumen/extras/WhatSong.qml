import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

// What song is this? Listens for ten seconds after a press, to the computer or the microphone, and asks Shazam through songrec
ExtraWindow {
    id: win
    extra: "whatsong"; title: "What song is this?"; implicitWidth: 420; implicitHeight: 300
    property string phase: ""        // listening | asking | "" when it's done
    property string note: ""
    property var song: null          // { title, artist }
    readonly property string file: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/lumen-song.wav"
    function listen(mic) {
        if (phase) return;
        song = null; note = "";
        const node = mic ? Pipewire.defaultAudioSource : Pipewire.defaultAudioSink; if (!node) { note = mic ? "No microphone" : "No speaker"; return }
        phase = "listening";
        ear.command = ["timeout", "-s", "INT", "10", "pw-record", "--target", node.name, ...(mic ? [] : ["-P", "{ stream.capture.sink = true }"]), "--rate", "44100", "--channels", "1", file]; ear.running = true;
    }
    Process { id: ear; onExited: { if (win.phase !== "listening") return; win.phase = "asking"; who.command = ["timeout", "30", "songrec", "audio-file-to-recognized-song", win.file]; who.running = true } }
    Process {
        id: who
        stdout: StdioCollector { id: said }
        onExited: code => {
            win.phase = ""; Quickshell.execDetached(["rm", "-f", win.file]);
            try { const t = JSON.parse(said.text).track; if (t?.title) { win.song = { title: String(t.title).slice(0, 200), artist: String(t.subtitle ?? "").slice(0, 200) }; return } win.note = "Shazam doesn't know it" } catch (e) { win.note = code === 0 ? "Shazam doesn't know it" : "Couldn't ask Shazam" }
        }
    }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", file])
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent; width: parent.width; spacing: 6
                Wave { visible: win.phase === "listening"; Layout.alignment: Qt.AlignHCenter; on: visible; bars: 15; tall: 50; thick: 6; spacing: 5; Layout.preferredHeight: 50 }
                Icon { visible: !win.phase; Layout.alignment: Qt.AlignHCenter; name: win.song ? "music_note" : "music_cast"; size: 40; color: Theme.accent }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; text: win.phase === "listening" ? "Listening" : win.phase === "asking" ? "Asking" : win.song ? win.song.title : win.note || "Listen to what?"; font.family: Theme.big; font.pixelSize: Theme.px(20); font.weight: Font.Bold }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; visible: text !== ""; text: win.song && !win.phase ? win.song.artist : ""; color: Theme.subtext }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter; spacing: 8
            PillButton { enabled: !win.phase; icon: "computer"; text: "This computer"; primary: true; onClicked: win.listen(false) }
            PillButton { enabled: !win.phase; icon: "mic"; text: "The room"; onClicked: win.listen(true) }
            PillButton { visible: win.song !== null; icon: "content_copy"; onClicked: Quickshell.execDetached(["wl-copy", "--", win.song.title + (win.song.artist ? " - " + win.song.artist : "")]) }
        }
        Label { Layout.alignment: Qt.AlignHCenter; text: "Shazam gets a fingerprint of the sound, not the recording"; color: Theme.muted; font.pixelSize: Theme.px(11) }
    }
}
