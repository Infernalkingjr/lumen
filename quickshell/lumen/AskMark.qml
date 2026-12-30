import QtQuick
import Quickshell
import Quickshell.Io

// While a card with a button is up, or an answer is being typed, this holds $XDG_RUNTIME_DIR/asking/lumen (see Phone Link's asked.py): a phone that's
// used as the touchpad can't click then. The folder is only there once Phone Link made it, and without it nothing happens here
Scope {
    readonly property bool asks: Prompt.on || Notifs.typing !== null || Notifs.popups.some(has) || Lumen.panel === "control" && Notifs.history.some(has)
    function has(n) { return (n?.actions?.length ?? 0) > 0 }
    Process {
        running: asks; stdinEnabled: true
        command: ["sh", "-c", '[ -d "$1" ] && exec flock -o "$1/lumen" cat; :', "sh", Quickshell.env("XDG_RUNTIME_DIR") + "/asking"]
    }
}
