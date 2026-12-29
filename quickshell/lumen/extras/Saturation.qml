import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

// Colour strength, with a small shader Hyprland puts over the whole screen
Scope {
    id: root
    readonly property real much: Extras.opt("saturation", "much")
    readonly property string path: Lumen.home + "/.cache/lumen/colour.frag"
    // one from your own config comes back after this
    property string was: ""
    function put(p) { Quickshell.execDetached(["hyprctl", "eval", `hl.config({ decoration = { screen_shader = ${JSON.stringify(p)} } })`]) }
    // written new for each strength, and set only once it's there
    onMuchChanged: if (first.done) file.write()
    Process { id: first; property bool done: false; running: true; command: ["sh", "-c", 'mkdir -p "$1"; hyprctl getoption -j decoration:screen_shader', "sh", Lumen.home + "/.cache/lumen"]
              stdout: StdioCollector { onStreamFinished: { try { const s = JSON.parse(text).str ?? ""; root.was = s === "[[EMPTY]]" || s === root.path ? "" : s } catch (e) {} first.done = true; file.write() } } }
    FileView {
        id: file
        path: root.path; printErrors: false; atomicWrites: true; preload: false
        function write() { setText(`#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    float grey = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
    fragColor = vec4(clamp(mix(vec3(grey), c.rgb, ${root.much.toFixed(2)}), 0.0, 1.0), c.a);
}
`) }
        onSaved: { root.put(""); again.restart() }       // the same path again isn't read again
    }
    Timer { id: again; interval: 60; onTriggered: root.put(root.path) }
    Connections { target: Hyprland; function onRawEvent(e) { if (e.name === "configreloaded") again.restart() } }
    Component.onDestruction: put(was)
}
