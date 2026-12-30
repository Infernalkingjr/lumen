import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Pick a part of the screen, and it's copied for you to paste on the search page that opens. Nothing is sent until you paste it there
Scope {
    readonly property var pages: ({ google: "https://images.google.com/", bing: "https://www.bing.com/visualsearch", tineye: "https://tineye.com/", yandex: "https://yandex.com/images/" })
    Connections { target: Extras; function onAct(id, what) { if (id === "picsearch" && !pick.running) pick.running = true } }
    Process {
        id: pick
        command: ["sh", "-c", 'g=$(slurp) || exit 3; grim -t png -g "$g" - | wl-copy -t image/png']
        onExited: code => { if (code === 3) return; if (code !== 0) { Action.show("block", "Couldn't copy that part"); return } Action.show("image_search", "Copied. Paste it on the page"); Quickshell.execDetached(["xdg-open", pages[Extras.opt("picsearch", "where")]]) }
    }
}
