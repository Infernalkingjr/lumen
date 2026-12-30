pragma Singleton
import QtQuick
import Quickshell

// The fonts to pick from. The ones that come with Lumen are only read when they're used or shown.
// scale: how much bigger or smaller a font is drawn, so changing it doesn't change how much fits.
Singleton {
    id: root
    readonly property var kinds: [{ v: "clean", name: "Clean" }, { v: "code", name: "Code and Nerd" }, { v: "pixel", name: "Pixel" }, { v: "block", name: "Blocky" }, { v: "all", name: "Everything" }]
    readonly property var own: [
        { family: "Inter", kind: "clean" },
        { family: "Google Sans Flex Freeze", name: "Rounded", kind: "clean", files: ["FlexRounded-R", "FlexRounded-M", "FlexRounded-B"], at: "fonts/" },
        { family: "JetBrainsMono Nerd Font", kind: "code", scale: 0.94 },
        { family: "CaskaydiaCove Nerd Font", kind: "code", scale: 0.96 },
        { family: "Space Mono", kind: "code", scale: 0.9, files: ["SpaceMono-Regular", "SpaceMono-Bold"] },
        { family: "Monocraft", kind: "pixel", scale: 0.92, files: ["Monocraft", "Monocraft-Bold"] },
        { family: "Pixelify Sans", kind: "pixel", scale: 1.05, files: ["PixelifySans"] },
        { family: "Jersey 10", kind: "pixel", scale: 1.3, files: ["Jersey10-Regular"] },
        { family: "VT323", kind: "pixel", scale: 1.25, files: ["VT323-Regular"] },
        { family: "Press Start 2P", kind: "pixel", scale: 0.66, files: ["PressStart2P-Regular"] },
        { family: "Doto", kind: "pixel", scale: 1.05, files: ["Doto"] },
        { family: "Silkscreen", kind: "block", scale: 0.86, files: ["Silkscreen-Regular", "Silkscreen-Bold"] },
        { family: "Bungee", kind: "block", scale: 0.84, files: ["Bungee-Regular"] },
        { family: "Rubik Mono One", kind: "block", scale: 0.72, files: ["RubikMonoOne-Regular"] },
        // only for the styles in extras/styles.js, not in the list to pick from
        { family: "Fredoka", quiet: true, scale: 1.04, files: ["Fredoka-Regular", "Fredoka-Bold"] },
        { family: "PT Serif", quiet: true, scale: 1.02, files: ["PTSerif-Regular", "PTSerif-Bold"] },
        { family: "Abril Fatface", quiet: true, scale: 0.94, files: ["AbrilFatface-Regular"] },
        { family: "UnifrakturCook", quiet: true, files: ["UnifrakturCook-Bold"] },
        { family: "Patrick Hand", quiet: true, scale: 1.16, files: ["PatrickHand-Regular"] },
        { family: "Young Serif", quiet: true, scale: 0.94, files: ["YoungSerif-Regular"] }
    ]
    property var installed: []
    property var wanted: ({})      // families whose files are read
    function find(family) { return own.find(f => f.family === family) ?? null }
    function name(family) { return find(family)?.name ?? family }
    function scale(family) { return find(family)?.scale ?? 1 }
    property var ready: ({})
    function use(family) { want.add(family); return !find(family)?.files || ready[family] ? family : "Inter" }
    // asking for a font inside a binding must not change what that binding depends on
    QtObject {
        id: want
        property var asked: ({})
        function add(f) { if (asked[f]) return; asked[f] = true; Qt.callLater(() => { root.wanted = Object.assign({}, want.asked) }) }
    }
    function readInstalled() { if (!installed.length) installed = Qt.fontFamilies().filter(f => /^[^\s\x00-\x1f"<>\\/;][^\x00-\x1f"<>\\/;]{0,63}$/.test(f) && !/^(Material Symbols|Noto Color)/.test(f)) }
    // what a kind shows. The Nerd fonts on this computer count as code fonts
    function list(kind, search) {
        const q = search.trim().toLowerCase(), have = installed;
        let out = own.filter(f => !f.quiet && (f.files || !have.length || have.includes(f.family)) && (kind === "all" || f.kind === kind));
        if (kind === "all" || kind === "code")
            out = out.concat(have.filter(f => !find(f) && (kind === "all" || /nerd font$/i.test(f))).map(f => ({ family: f, kind: "all" })));
        return out.filter(f => (f.name ?? f.family).toLowerCase().includes(q));
    }

    Variants {
        model: root.own.filter(f => f.files && root.wanted[f.family])
        Scope {
            id: one
            required property var modelData
            Variants {
                model: one.modelData.files
                Scope { required property string modelData; FontLoader {
                    source: Qt.resolvedUrl((one.modelData.at ?? "fonts/extra/") + modelData + ".ttf")
                    onStatusChanged: if (status === FontLoader.Ready) Qt.callLater(() => { root.ready = Object.assign({}, root.ready, { [one.modelData.family]: true }) })
                } }
            }
        }
    }
}
