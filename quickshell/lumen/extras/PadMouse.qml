import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

// A controller moves the pointer. pad.py reads it and moves a pointer of its own, only on this desktop. It rests while a window fills the screen: that's a game
Scope {
    id: root
    readonly property bool rest: Sys.locked || (Hyprland.focusedWorkspace?.hasFullscreen ?? false)
    property var pads: []
    onRestChanged: say()
    function say() { if (pad.running) pad.write((rest ? "rest" : "go") + "\n") }
    Process {
        id: pad
        running: true; command: ["python3", "-I", Quickshell.shellPath("extras/pad.py"), String(Extras.opt("padmouse", "speed"))]
        stdinEnabled: true; onStarted: root.say()
        stdout: SplitParser { onRead: line => { let j; try { j = JSON.parse(line) } catch (e) { return } if (j.name) Action.show("sports_esports", j.name + (j.here ? " moves the mouse" : " is gone")) } }
        onExited: again.start()
        onCommandChanged: if (running) running = false
    }
    Timer { id: again; interval: 3000; onTriggered: pad.running = true }
}
