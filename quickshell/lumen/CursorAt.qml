import Quickshell.Io

// Where the mouse is
Process {
    id: p
    signal read(int x, int y)
    command: ["hyprctl", "cursorpos"]
    stdout: StdioCollector { onStreamFinished: { const m = /(-?\d+), (-?\d+)/.exec(text); if (m) p.read(+m[1], +m[2]) } }
}
