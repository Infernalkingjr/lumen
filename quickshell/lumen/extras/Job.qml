import Quickshell.Io

// A command that's run once in a while, and what it said: Job { onDone: text => … }. Nothing when it failed
Process {
    id: j
    signal done(string text)
    stdout: StdioCollector { id: o }
    onExited: code => j.done(code === 0 ? o.text : "")
}
