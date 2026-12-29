import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../ActionRules.js" as Keys

// Shortcuts and clicks on the screen while it's recorded. Hyprland tells about a key; a plain letter is left out there already,
// so it never gets here: what's typed in a password box looks like any other typing.
Scope {
    id: root
    readonly property bool on: Sys.recording
    readonly property bool keys: Extras.opt("showkeys", "keys") || Extras.opt("showkeys", "all")
    readonly property string lua: !on ? "" : off + (keys ? `
        local held = {}
        local mods = { [37] = "ctrl", [105] = "ctrl", [64] = "alt", [133] = "super", [134] = "super", [50] = "shift", [62] = "shift" }
        lumen_keys.sub = hl.on("input.keyboard.key", function(code, _, state)
            if mods[code] then held[code] = state == 1 or nil return end
            if state ~= 1 then return end
            local m = {} for c in pairs(held) do m[mods[c]] = true end
            if not (m.ctrl or m.alt or m.super${Extras.opt("showkeys", "all") ? " or true" : ""}) then return end
            hl.dispatch(hl.dsp.event("lumen-key " .. code .. (m.super and " super" or "") .. (m.ctrl and " ctrl" or "") .. (m.alt and " alt" or "") .. (m.shift and " shift" or "")))
        end)` : "") + (Extras.opt("showkeys", "clicks") ? `
        for _, b in ipairs({ 272, 273 }) do table.insert(lumen_keys.binds, hl.bind("mouse:" .. b, function() local p = hl.get_cursor_pos() hl.dispatch(hl.dsp.event("lumen-click " .. math.floor(p.x) .. " " .. math.floor(p.y) .. " " .. b)) end, { non_consuming = true, ignore_mods = true, description = "Lumen shows clicks" })) end` : "")
    // takes away what's still there from before, by its handle: a bind of your own on the same button stays
    readonly property string off: "if lumen_keys then pcall(function() if lumen_keys.sub then lumen_keys.sub:remove() end end) for _, b in ipairs(lumen_keys.binds) do pcall(function() b:remove() end) end end lumen_keys = { binds = {} } "
    property bool sent: false
    onLuaChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: if (sent) Quickshell.execDetached(["hyprctl", "eval", off])
    function tell() { if (lua) { sent = true; Quickshell.execDetached(["hyprctl", "eval", lua]) } else if (sent) { sent = false; shown = []; clicks = []; Quickshell.execDetached(["hyprctl", "eval", off]) } }
    property var shown: []           // { text, n, at }
    property var clicks: []
    property int count: 0
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "configreloaded") { root.tell(); return }
            if (e.name !== "custom" || !root.on) return;
            const p = e.data.split(" ");
            if (p[0] === "lumen-key") {
                const m = { meta: p.includes("super"), ctrl: p.includes("ctrl"), alt: p.includes("alt"), shift: p.includes("shift") }, any = m.meta || m.ctrl || m.alt;
                const text = Keys.name((m.meta ? "SUPER + " : "") + (m.ctrl ? "CTRL + " : "") + (m.alt ? "ALT + " : "") + (m.shift ? "SHIFT + " : "") + "code:" + p[1]); if (!text) return;
                const l = root.shown[root.shown.length - 1], line = { id: ++root.count, text: any || text.length > 1 ? text : text.toLowerCase(), n: 1, at: Date.now() };
                root.shown = l && l.text === line.text && line.at - l.at < 1500 ? [...root.shown.slice(0, -1), Object.assign({}, line, { n: l.n + 1 })] : [...root.shown, line].slice(-4); gone.restart();
            } else if (p[0] === "lumen-click") root.clicks = [...root.clicks, { id: ++root.count, x: Number(p[1]), y: Number(p[2]), right: p[3] === "273" }].slice(-6);
        }
    }
    Timer { id: gone; interval: 1800; onTriggered: root.shown = [] }
    Variants {
        model: root.on ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            readonly property bool here: Lumen.focusedScreen() === modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore; color: "transparent"; mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "lumen-keys"
            Row {
                visible: win.here
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 60 }
                spacing: 8
                Repeater {
                    model: root.shown
                    Rectangle {
                        required property var modelData
                        width: t.implicitWidth + 32; height: 46; radius: Theme.r(14); color: Theme.alpha(Theme.ground, 0.92); border.width: 1; border.color: Theme.alpha(Theme.text, 0.15)
                        Label { id: t; anchors.centerIn: parent; text: modelData.text + (modelData.n > 1 ? "  × " + modelData.n : ""); font.pixelSize: Theme.px(18); font.weight: Font.DemiBold }
                    }
                }
            }
            Repeater {
                model: ScriptModel { values: root.clicks.filter(c => c.x >= win.modelData.x && c.x < win.modelData.x + win.modelData.width && c.y >= win.modelData.y && c.y < win.modelData.y + win.modelData.height); objectProp: "id" }
                Rectangle {
                    id: ring
                    required property var modelData
                    readonly property color c: modelData.right ? Theme.yellow : Theme.accent
                    x: modelData.x - win.modelData.x - width / 2; y: modelData.y - win.modelData.y - height / 2; width: 24; height: width; radius: width / 2
                    color: Theme.alpha(c, 0.25); border.width: 3; border.color: c
                    ParallelAnimation {
                        running: true
                        NumberAnimation { target: ring; property: "width"; to: 56; duration: 450; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 450; easing.type: Easing.InQuad }
                        onFinished: root.clicks = root.clicks.filter(c => c.id !== ring.modelData.id)
                    }
                }
            }
        }
    }
}
