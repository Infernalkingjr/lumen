import QtQuick
import QtQuick.Effects
import Quickshell.Io
import ".."

// A photo with a white edge, from a folder that has a folder for each person. Everyone gets the same share, however many pictures there are of them
Item {
    id: p
    readonly property string folder: Extras.opt("peopleframe", "folder").trim().replace(/^~(?=\/|$)/, Lumen.home)
    readonly property int every: Extras.opt("peopleframe", "every") * 60000
    property var people: ({})        // name → its pictures
    property var unseen: ({})          // name → the ones that haven't been shown yet
    property var turn: []            // who comes next
    property string who: ""
    property string next: ""
    property string shown: ""
    property int bad: 0
    property real since: 0
    property bool looked: false
    implicitWidth: 232; implicitHeight: 268
    function shuffle(l) { l = l.slice(); for (let i = l.length - 1; i > 0; i--) { const k = Math.floor(Math.random() * (i + 1)); [l[i], l[k]] = [l[k], l[i]] } return l }
    function step() {
        const names = Object.keys(people); if (!names.length || check.running) return;
        if (!turn.length) { let l = shuffle(names); if (l.length > 1 && l[0] === who) l.push(l.shift()); turn = l }
        const n = turn[0]; turn = turn.slice(1);
        if (!unseen[n]?.length) unseen[n] = shuffle(people[n]);
        next = unseen[n].pop(); check.who = n; check.running = true;
    }
    onFolderChanged: again.restart()
    Component.onCompleted: again.restart()
    Timer { id: again; interval: 500; onTriggered: { p.looked = false; p.people = {}; p.unseen = {}; p.turn = []; p.shown = ""; p.bad = 0; if (p.folder.startsWith("/")) list.running = true } }
    Process {
        id: list
        command: ["find", "-L", p.folder, "-mindepth", "1", "-maxdepth", "2", "-type", "f", "-not", "-path", "*/.*", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-printf", "%P\\0"]
        stdout: StdioCollector { onStreamFinished: {
            const o = {}; for (const f of text.split("\0").filter(x => x).slice(0, 5000)) { const at = f.indexOf("/"), n = at < 0 ? "" : f.slice(0, at); (o[n] = o[n] ?? []).push(p.folder + "/" + f) }
            p.people = o; p.looked = true; p.step();
        } }
    }
    Process {
        id: check
        property string who
        command: ["timeout", "5", Lumen.home + "/.local/bin/lumen-do", "picture", p.next]
        onExited: code => { if (!Object.keys(p.people).includes(who)) return; if (code === 0) { p.shown = p.next; p.who = who; p.since = Date.now(); p.bad = 0 } else if (++p.bad < 20) Qt.callLater(p.step) }
    }
    Timer { interval: Math.min(p.every, 60000); repeat: true; running: p.shown !== "" && !Desktop.covered && !Sys.locked; onTriggered: if (Date.now() - p.since >= p.every - 500) p.step() }
    Rectangle {
        x: 6; y: 6; width: 220; height: 256; rotation: 1.4; antialiasing: true; color: "#fbf9f3"
        layer.enabled: true; layer.smooth: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.4; shadowBlur: 0.7; shadowVerticalOffset: 5 }
        Rectangle {
            x: 12; y: 12; width: 196; height: 196; color: "#d9d5ca"; clip: true
            Image { anchors.fill: parent; source: p.shown ? "file://" + p.shown.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; autoTransform: true; retainWhileLoading: true; sourceSize.width: 400 }
            Label { visible: !p.shown; anchors { fill: parent; margins: 14 } horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: "#5d584c"; font.pixelSize: 12
                    text: p.looked || !p.folder.startsWith("/") ? "Make a folder for each person in " + Extras.opt("peopleframe", "folder") + " and put their pictures in it" : "" }
        }
        Text { x: 12; y: 211; width: 196; height: 38; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText; elide: Text.ElideRight; text: p.shown && Extras.opt("peopleframe", "names") ? p.who : ""; color: "#38332a"; font.family: Fonts.use("Patrick Hand"); font.pixelSize: 24 }
        MouseArea { anchors.fill: parent; enabled: p.shown !== ""; cursorShape: Qt.PointingHandCursor; onClicked: p.step() }
    }
}
