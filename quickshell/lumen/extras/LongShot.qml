import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// A whole page in one picture: pick the part that scrolls, scroll down slowly, and press Done
Scope {
    id: root
    property var area: null          // { screen, x, y, w, h } on that screen
    property int rows: 0
    property bool lost: false
    Connections { target: Extras; function onAct(id, what) { if (id === "longshot") { if (root.area) root.end("done"); else if (!pick.running) pick.running = true } } }
    Component.onDestruction: Extras.dot("longshot", null)
    Process {
        id: pick
        command: ["slurp"]
        stdout: StdioCollector { id: said }
        onExited: code => {
            const m = /^(-?\d+),(-?\d+) (\d+)x(\d+)/.exec(said.text.trim()); if (code !== 0 || !m) return;
            const s = Quickshell.screens.find(s => +m[1] >= s.x && +m[1] < s.x + s.width && +m[2] >= s.y && +m[2] < s.y + s.height) ?? Lumen.focusedScreen();
            const a = { screen: s, x: +m[1] - s.x, y: +m[2] - s.y, w: +m[3], h: +m[4] };
            // the bar with "Done" may not be in the picture: there has to be room for it above or below
            if (a.y < 64 && a.y + a.h > s.height - 64) a.h = s.height - 64 - a.y;
            if (a.w < 80 || a.h < 80) { Action.show("swipe_down", "That part is too small"); return }
            root.rows = a.h; root.lost = false; root.area = a; soon.restart();
        }
    }
    Timer { id: soon; interval: 350; onTriggered: { const a = root.area; if (!a) return; work.stdinEnabled = true; work.command = [LaunchMore.tool, "scroll", (a.x + a.screen.x) + "," + (a.y + a.screen.y), a.w + "x" + a.h, Lumen.home + "/Pictures/Screenshots/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + "_long.png"]; work.running = true } }
    function end(how) { if (work.running) { work.write(how + "\n"); if (how !== "done") area = null } else area = null }
    Process {
        id: work
        stdout: SplitParser { onRead: line => {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.rows) root.rows = j.rows; if (j.lost !== undefined) root.lost = j.lost;
            if (j.made) { Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", j.made]); Notifs.note({ app: "Lumen", icon: "swipe_down", title: "Long screenshot saved", text: j.rows + " pixels high. Copied, and in Pictures/Screenshots", image: "file://" + j.made, actions: [{ label: "Open", run: () => Quickshell.execDetached(["xdg-open", j.made]) }] }) }
            if (j.error) Action.show("swipe_down", j.error);
        } }
        onExited: root.area = null
    }
    LazyLoader {
        active: root.area !== null
        PanelWindow {
            id: win
            screen: root.area?.screen ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-longshot"; WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: bar }
            readonly property var a: root.area ?? { x: 0, y: 0, w: 0, h: 0 }
            // everything around it is a bit darker, nothing lies on it
            component Dark: Rectangle { color: "#66000000" }
            Dark { width: parent.width; height: win.a.y } Dark { y: win.a.y + win.a.h; width: parent.width; height: parent.height - y }
            Dark { y: win.a.y; width: win.a.x; height: win.a.h } Dark { x: win.a.x + win.a.w; y: win.a.y; width: parent.width - x; height: win.a.h }
            Rectangle {
                id: bar
                x: Math.max(8, Math.min(win.width - width - 8, win.a.x + win.a.w / 2 - width / 2)); y: win.a.y + win.a.h + 58 < win.height ? win.a.y + win.a.h + 10 : win.a.y - 56
                width: line.implicitWidth + 28; height: 46; radius: Theme.r(23); color: Theme.ground; border.width: 1; border.color: Theme.alpha(Theme.text, 0.12)
                RowLayout {
                    id: line
                    anchors.centerIn: parent; spacing: 10
                    Label { text: root.lost ? "Too fast. Scroll back a bit" : root.rows > win.a.h * (win.screen?.devicePixelRatio ?? 1) + 4 ? root.rows + " pixels so far" : "Now scroll down slowly"; color: root.lost ? Theme.yellow : Theme.text; font.features: { "tnum": 1 } }
                    PillButton { implicitHeight: 30; icon: "close"; onClicked: root.end("no") }
                    PillButton { implicitHeight: 30; icon: "check"; text: "Done"; primary: true; onClicked: root.end("done") }
                }
            }
        }
    }
}
