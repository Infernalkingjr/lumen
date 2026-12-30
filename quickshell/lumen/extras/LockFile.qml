import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// One small file for the lock screen, in ~/.cache/lumen/lock, that only you can read: LockFile { name: "cards"; text: … }
Scope {
    id: f
    required property string name
    property string text: ""
    onTextChanged: soon.restart()
    Component.onCompleted: soon.restart()
    Timer { id: soon; interval: 120; onTriggered: if (put.running) restart(); else put.running = true }
    Process {
        id: put
        command: ["sh", "-c", 'umask 077; d="$HOME/.cache/lumen/lock"; mkdir -p "$d"; cat > "$d/$1.new" && mv "$d/$1.new" "$d/$1"', "sh", f.name]
        stdinEnabled: true; onStarted: { write(f.text + "\n"); stdinEnabled = false } onExited: stdinEnabled = true
    }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", Lumen.home + "/.cache/lumen/lock/" + name])
}
