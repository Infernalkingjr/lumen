import QtQuick
import Quickshell.Io
import ".."

// A small terminal for one command at a time: what you type here runs in bash, in the folder you were in. Not for programs with a screen of their own
Item {
    id: t
    signal typing(bool on)
    property string cwd: Lumen.home
    property var past: []
    property int back: -1
    property string out: ""
    readonly property int most: 20000
    readonly property string where: cwd === Lumen.home ? "~" : cwd.startsWith(Lumen.home + "/") ? "~" + cwd.slice(Lumen.home.length) : cwd
    implicitWidth: 288; implicitHeight: 210
    function add(s) { s = (out + s).replace(/\r\n/g, "\n"); out = s.length > most ? s.slice(s.indexOf("\n", s.length - most) + 1) : s }
    function run(c) {
        c = c.trim(); if (!c) return;
        past = [...past.filter(p => p !== c), c].slice(-50); back = -1;
        if (c === "clear") { out = ""; return }
        add("$ " + c + "\n"); proc.stopped = false; proc.what = c; proc.running = true;
    }
    Process {
        id: proc
        property string what
        property bool stopped: false
        // a minute, then it's stopped. The folder it ends in is told on a channel of its own
        command: ["timeout", "-k", "2", "60", "bash", "-c", 'cd -- "$1" 2>/dev/null || cd; trap \'printf "\\036%s\\036" "$PWD"\' EXIT; eval "$2"', "bash", t.cwd, what]
        environment: ({ TERM: "dumb", NO_COLOR: "1", PAGER: "cat", GIT_PAGER: "cat", COLUMNS: "44" })
        stdout: SplitParser { splitMarker: ""; onRead: d => { const m = /\x1e([^\x1e]*)\x1e/.exec(d); if (m) { if (m[1].startsWith("/")) t.cwd = m[1]; d = d.replace(m[0], "") } t.add(t.plain(d)) } }
        stderr: SplitParser { splitMarker: ""; onRead: d => t.add(t.plain(d)) }
        onExited: code => { if (t.out && !t.out.endsWith("\n")) t.add("\n"); if (stopped) t.add("stopped\n"); else if (code === 124) t.add("stopped after a minute\n") }
    }
    function plain(s) { return s.replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\x1b\][^\x07]*(\x07|\x1b\\)/g, "").replace(/[\x00-\x08\x0b\x0c\x0e-\x1f]/g, "") }
    Flickable {
        id: view
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: line.top; bottomMargin: 6 }
        clip: true; contentHeight: log.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
        TextEdit { id: log; width: view.width; readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; text: t.out.replace(/\n$/, ""); color: Theme.subtext; font.family: Theme.mono; font.pixelSize: 11; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg }
    }
    Label { visible: !t.out; anchors { left: parent.left; right: parent.right; top: parent.top } text: "Type a command. Ctrl+C stops it"; color: Theme.muted; font.family: Theme.mono; font.pixelSize: 11 }
    Item {
        id: line
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 26
        HoverHandler { id: over; cursorShape: Qt.IBeamCursor }
        Label { id: place; anchors.verticalCenter: parent.verticalCenter; text: (t.where.length > 18 ? "…" + t.where.slice(-17) : t.where) + (proc.running ? " …" : " $"); color: Theme.accent; font.family: Theme.mono; font.pixelSize: 12; font.weight: Font.Bold }
        TextInput {
            id: input
            anchors { left: place.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
            clip: true; maximumLength: 1000; color: Theme.text; font.family: Theme.mono; font.pixelSize: 12; selectByMouse: true; selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            readonly property bool wants: over.hovered || activeFocus
            onWantsChanged: t.typing(wants)
            onAccepted: if (!proc.running) { t.run(text); text = "" }
            Keys.onPressed: e => {
                const l = t.past;
                if (e.key === Qt.Key_Up && l.length) { t.back = t.back < 0 ? l.length - 1 : Math.max(0, t.back - 1); text = l[t.back]; e.accepted = true }
                else if (e.key === Qt.Key_Down && t.back >= 0) { t.back = t.back + 1 >= l.length ? -1 : t.back + 1; text = t.back < 0 ? "" : l[t.back]; e.accepted = true }
                else if (e.key === Qt.Key_C && (e.modifiers & Qt.ControlModifier) && !selectedText) { if (proc.running) { proc.stopped = true; proc.signal(15) } else text = ""; e.accepted = true }
                else if (e.key === Qt.Key_L && (e.modifiers & Qt.ControlModifier)) { t.out = ""; e.accepted = true }
                else if (e.key === Qt.Key_Escape) { focus = false; e.accepted = true }
            }
        }
    }
    Component.onDestruction: if (proc.running) proc.signal(15)
}
