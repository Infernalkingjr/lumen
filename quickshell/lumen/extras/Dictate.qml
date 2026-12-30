import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Listens while its sign is on the island, and never by itself. The recording is in memory's own folder, and gone once it's words
Scope {
    id: root
    property string who: ""          // dictate or askvoice, while it's busy
    property string phase: ""        // "" | listening | reading
    readonly property string wav: Quickshell.env("XDG_RUNTIME_DIR") + "/lumen-said.wav"
    function key(id) { if (phase === "") begin(id); else if (phase === "listening") rec.signal(15) }
    // nothing at a locked screen: not the start, not the words, and what was half said is thrown away
    Open { id: open_ }
    Open { id: watch }
    function begin(id) { if (Sys.locked || Prompt.on) return; open_.when(() => { if (root.phase !== "") return; root.who = id; root.phase = "listening"; most.restart(); rec.running = true }) }
    function drop() { if (phase === "") return; end(); if (rec.running) rec.signal(15); if (hear.running) hear.signal(15); sweep.restart() }
    Timer { id: sweep; interval: 600; onTriggered: if (root.phase === "") Quickshell.execDetached(["rm", "-f", "--", root.wav]) }        // the recorder may still have been writing
    Timer { interval: 600; repeat: true; running: root.phase !== ""; onTriggered: watch.when(() => {}, () => root.drop()) }
    Connections { target: Sys; function onLockedChanged() { if (Sys.locked) root.drop() } }
    Connections { target: Prompt; function onOnChanged() { if (Prompt.on) root.drop() } }       // nothing is typed into a password
    function end(title, text) { phase = ""; most.stop(); Quickshell.execDetached(["rm", "-f", "--", wav]); if (title) Notifs.note({ key: "dictate", icon: "mic_off", title: title, text: text ?? "", seconds: 8 }) }
    onPhaseChanged: { for (const id of ["dictate", "askvoice"]) Extras.dot(id, phase && who === id ? { icon: phase === "listening" ? "mic" : "more_horiz", tone: phase === "listening" ? "red" : "accent", what: "go" } : null) }
    Timer { id: most; interval: 120000; onTriggered: rec.signal(15) }
    Connections { target: Extras; function onAct(id, what) { if (id === "dictate" || id === "askvoice") root.key(id) } }
    LazyLoader { active: Extras.on("dictate"); HotKey { extra: "dictate"; name: "Write by talking"; onDown: root.key("dictate") } }
    LazyLoader { active: Extras.on("askvoice"); HotKey { extra: "askvoice"; name: "Ask with your voice"; onDown: root.key("askvoice") } }
    Process {
        id: rec
        command: ["sh", "-c", 'umask 077; exec pw-record --rate 16000 --channels 1 --format s16 -- "$1"', "sh", root.wav]
        onExited: code => { if (root.phase !== "listening") return; most.stop(); root.phase = "reading"; hear.running = true }
    }
    // whisper-cli with a model, or voxtype, which brings its own
    Process {
        id: hear
        command: ["sh", "-c", `f=$1 l=$3; [ "$(stat -c %s "$f" 2>/dev/null || echo 0)" -gt 9000 ] || exit 4
if command -v whisper-cli >/dev/null; then
    case $2 in "~/"*) m=$HOME/\${2#"~/"} ;; ?*) m=$2 ;; *) for m in "$HOME"/.local/share/lumen/whisper/*.bin /usr/share/whisper.cpp-model*/*.bin "$HOME"/.local/share/voxtype/models/*.bin; do [ -f "$m" ] && break; done ;; esac
    [ -f "$m" ] && exec whisper-cli -m "$m" -l "$l" -nt -np -f "$f" 2>/dev/null
    command -v voxtype >/dev/null || exit 6
fi
command -v voxtype >/dev/null || exit 5
exec voxtype -q transcribe "$f" 2>/dev/null`, "sh", root.wav, Extras.opt(root.who || "dictate", "model"), /^[a-z]{2,4}$/.test(Extras.opt(root.who || "dictate", "lang")) ? Extras.opt(root.who || "dictate", "lang") : "auto"]
        stdout: StdioCollector { id: said }
        onExited: code => {
            if (root.phase !== "reading") return;        // thrown away
            // what isn't speech comes in brackets
            const t = said.text.split("\n").filter(l => !/^(Loading|Processing|Audio format|Resampling|\[?\d{4}-)/.test(l.trim())).join(" ").replace(/[\[(][^\])]{0,40}[\])]/g, " ").replace(/[\x00-\x1f\x7f]/g, " ").replace(/\s+/g, " ").trim().slice(0, 4000);
            if (code === 5) root.end("Nothing here understands speech", "It needs whisper-cpp and a model, or voxtype"); else if (code === 6) root.end("There's no Whisper model", "Put one in ~/.local/share/lumen/whisper, or say in the settings where it is");
            else if (code === 4 || code === 0 && !t) root.end("I didn't hear anything"); else if (code !== 0) root.end("That couldn't be understood", "Try once more");
            else {
                const who = root.who; root.end();
                open_.when(() => { if (Sys.locked || Prompt.on) return; if (who === "askvoice") { Lumen.panel = "ask"; Qt.callLater(() => open_.when(() => { if (!Sys.locked) Ask.run(t) })) } else { type.text = t; type.running = true } });
            }
        }
    }
    Process { id: type; property string text; command: ["sh", "-c", 'case $(timeout 3 hyprctl locked -j) in *false*) exec wtype - ;; esac']; stdinEnabled: true; onStarted: { write(text); text = ""; stdinEnabled = false } onExited: code => { stdinEnabled = true; if (code) root.end("It couldn't be typed", "It needs wtype") } }
    Component.onDestruction: { Extras.dot("dictate", null); Extras.dot("askvoice", null); Quickshell.execDetached(["rm", "-f", "--", wav]) }
}
