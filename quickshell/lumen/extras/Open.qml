import Quickshell.Io

// Is the screen open, asked of Hyprland itself right now (Sys.locked can be a few seconds old): Open { id: open_ }, then open_.when(() => …, () => …).
// No answer counts as locked
Process {
    id: o
    property var yes: null
    property var no: null
    function when(yes, no) { if (running) return false; o.yes = yes; o.no = no ?? null; running = true; return true }
    command: ["timeout", "3", "hyprctl", "locked", "-j"]
    stdout: StdioCollector { id: out }
    onExited: { let l = true; try { l = JSON.parse(out.text).locked !== false } catch (e) {} const f = l ? no : yes; yes = null; no = null; if (f) f() }
}
