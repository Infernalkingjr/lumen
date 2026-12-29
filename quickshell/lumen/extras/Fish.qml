import QtQuick
import ".."

// One fish: drawn once, then only its picture swings
Item {
    id: f
    property string name
    property int kind: 0             // 0 clown · 1 blue tang · 2 goldfish · 3 angelfish · 4 tetra
    property real big: 1
    property real swing: 0           // where in its stroke it is
    property real facing: 1
    property bool named: true
    width: 230 * big; height: 180 * big
    Canvas {
        id: cv
        width: 230; height: 180; visible: false
        onPaint: {
            const c = getContext("2d"); c.reset();
            const path = (d, fill, line) => { c.beginPath(); c.path = d; if (fill) { c.fillStyle = fill; c.fill() } if (line) { c.strokeStyle = line; c.lineWidth = 2; c.stroke() } };
            const grad = (a, b, m, y0, y1) => { const g = c.createLinearGradient(0, y0, 0, y1); g.addColorStop(0, a); g.addColorStop(0.5, m); g.addColorStop(1, b); return g };
            const rays = (x, y, list, col) => { c.strokeStyle = col; c.lineWidth = 1.2; for (const p of list) { c.beginPath(); c.moveTo(x, y); c.quadraticCurveTo((x + p[0]) / 2, (y + p[1]) / 2 + 2, p[0], p[1]); c.stroke() } };
            const inside = (d, draw) => { c.save(); c.beginPath(); c.path = d; c.clip(); draw(); c.restore() };
            const eye = (x, y, r) => { c.fillStyle = "#f7f4e6"; c.beginPath(); c.ellipse(x - r, y - r, 2 * r, 2 * r); c.fill(); c.fillStyle = "#14161c"; const q = r * 0.62; c.beginPath(); c.ellipse(x - q + r * 0.15, y - q, 2 * q, 2 * q); c.fill(); c.fillStyle = "#ffffff"; c.beginPath(); c.ellipse(x + r * 0.05, y - r * 0.5, r * 0.42, r * 0.42); c.fill() };
            const mouth = (x, y) => { c.strokeStyle = "rgba(0,0,0,0.40)"; c.lineWidth = 1.8; c.beginPath(); c.moveTo(x, y); c.quadraticCurveTo(x - 5, y + 4, x - 10, y + 2); c.stroke() };
            if (f.kind === 0) {
                const b = "M58 92 C76 54 128 42 170 60 C194 70 204 84 204 92 C204 102 192 116 168 124 C126 138 76 128 58 92 Z", o = "#f0711e";
                path("M64 92 C48 74 34 62 20 62 C14 76 16 84 22 92 C16 102 14 112 20 124 C36 122 50 110 64 92 Z", o, "#231a18"); rays(60, 92, [[24, 70], [22, 82], [22, 102], [24, 114]], "#a8440c");
                path("M92 56 C104 34 124 32 134 44 C146 34 160 38 168 60 L130 66 Z", o, "#231a18"); path("M96 126 C104 146 124 148 138 130 L120 120 Z", o, "#231a18");
                path(b, grad("#c9500f", "#ff9a4a", o, 48, 132));
                inside(b, () => { for (const [x, w] of [[158, 16], [112, 20], [72, 11]]) { const s = `M${x - w / 2} 30 C${x + w} 70 ${x + w} 112 ${x - w / 2} 150 L${x + w / 2 + 3} 150 C${x + w * 2.1} 112 ${x + w * 2.1} 70 ${x + w / 2 + 3} 30 Z`; path(s, "#fbf7ee", "#231a18") } c.fillStyle = "rgba(255,255,255,0.15)"; c.fillRect(50, 52, 160, 12) });
                path("M134 94 C120 94 106 104 104 116 C116 122 132 114 140 102 Z", "#f58a3a", "#231a18"); eye(186, 82, 6.5); mouth(203, 95);
            } else if (f.kind === 1) {
                const b = "M56 92 C72 48 126 30 168 52 C194 66 206 82 206 90 C206 102 190 122 164 130 C122 146 74 134 56 92 Z";
                path("M62 92 C44 66 30 54 18 50 C24 72 26 82 25 92 C26 102 24 114 18 134 C32 130 46 116 62 92 Z", "#ffd02e", "#17224a"); path("M80 62 C100 30 146 22 176 50 L150 56 C124 48 100 52 80 62 Z", "#1c3f9e"); path("M82 124 C104 150 142 152 168 130 L140 126 Z", "#1c3f9e");
                path(b, grad("#1b4fc4", "#4d8df0", "#2a66dc", 40, 140));
                inside(b, () => { path("M54 84 C88 48 140 40 176 58 C150 58 126 66 112 80 C126 78 142 84 140 96 C132 110 110 106 100 92 C88 96 72 102 54 100 Z", "#0f1a3c"); path("M50 88 L74 92 L50 97 Z", "#ffd02e") });
                path("M150 96 C138 92 122 98 116 110 C128 118 144 112 152 104 Z", "#ffd651", "#17224a"); eye(186, 78, 6); mouth(205, 92);
            } else if (f.kind === 2) {
                const b = "M78 92 C90 56 134 46 170 62 C192 72 202 84 202 92 C202 104 188 120 162 128 C128 138 92 128 78 92 Z";
                path("M84 92 C64 62 40 46 14 44 C10 62 22 76 40 88 C24 94 8 110 8 136 C34 140 66 122 84 92 Z", "rgba(246,161,60,0.88)"); path("M82 94 C66 98 52 114 48 138 C66 138 82 122 90 104 Z", "rgba(242,138,42,0.82)"); rays(80, 92, [[22, 52], [26, 66], [16, 122], [26, 130], [40, 90], [54, 130]], "rgba(217,111,26,0.50)");
                path("M104 58 C108 30 134 26 158 40 L154 60 Z", "rgba(245,154,52,0.85)"); path("M112 124 C106 142 112 152 124 156 C132 146 136 136 136 128 Z", "rgba(245,154,52,0.78)");
                path(b, grad("#e06a12", "#ffd79a", "#f79431", 50, 134));
                inside(b, () => { c.strokeStyle = "rgba(184,79,10,0.33)"; c.lineWidth = 1.2; for (let y = 60; y < 128; y += 9) for (let x = 84 + (y % 2) * 6; x < 160; x += 12) { c.beginPath(); c.arc(x, y, 6, -1.2, 1.2); c.stroke() } });
                path("M146 100 C132 100 122 112 122 124 C136 126 148 116 152 106 Z", "rgba(255,189,108,0.85)"); c.strokeStyle = "rgba(184,79,10,0.60)"; c.beginPath(); c.arc(156, 92, 18, -1, 1); c.stroke(); eye(182, 82, 7); mouth(201, 96);
            } else if (f.kind === 3) {
                const b = "M78 92 C96 58 136 44 166 66 C186 80 196 88 198 94 C192 104 182 112 164 122 C134 138 96 126 78 92 Z";
                path("M82 92 C66 76 52 70 36 68 C44 84 44 100 36 118 C54 116 68 108 82 92 Z", "rgba(233,226,200,0.88)"); rays(78, 92, [[42, 74], [44, 86], [44, 100], [42, 112]], "rgba(165,152,112,0.60)");
                path("M100 64 C96 34 70 14 54 8 C84 6 132 18 150 58 Z", "rgba(222,213,178,0.94)"); path("M100 120 C94 148 70 166 52 174 C84 176 130 160 148 128 Z", "rgba(222,213,178,0.94)"); path("M152 116 C150 140 140 160 130 174", "", "#cfc49c");
                path(b, grad("#f4eed6", "#fffdf2", "#e6dcb8", 50, 134));
                for (const x of [96, 128, 162]) { c.save(); c.beginPath(); c.path = b + "M100 64 C96 34 70 14 54 8 C84 6 132 18 150 58 Z M100 120 C94 148 70 166 52 174 C84 176 130 160 148 128 Z"; c.clip(); path(`M${x - 6} 0 C${x + 8} 60 ${x + 8} 124 ${x - 6} 180 L${x + 6} 180 C${x + 20} 124 ${x + 20} 60 ${x + 6} 0 Z`, "rgba(43,42,44,0.88)"); c.restore() }
                eye(180, 86, 6); mouth(197, 97);
            } else {
                const b = "M60 92 C84 70 140 64 176 80 C192 86 198 90 198 93 C196 100 184 106 168 110 C134 118 86 114 60 92 Z";
                path("M66 92 C50 78 38 72 24 70 C32 84 32 100 24 116 C40 114 54 106 66 92 Z", "rgba(216,230,238,0.56)"); path("M112 74 C112 58 122 52 134 52 L140 74 Z", "rgba(216,230,238,0.56)"); path("M104 112 C106 124 114 130 124 130 L128 112 Z", "rgba(224,96,112,0.56)");
                path(b, grad("#6b7f8c", "#eef3f2", "#b9c9cd", 66, 116)); inside(b, () => { path("M66 86 C100 76 150 74 198 86 L198 93 C150 84 100 86 66 94 Z", "#2fd6f0"); path("M56 94 C90 96 112 98 128 100 L120 116 L56 112 Z", "#e6304a") }); eye(182, 87, 6.5); mouth(197, 95);
            }
        }
    }
    ShaderEffectSource { id: still; sourceItem: cv; live: false; visible: false; Component.onCompleted: Qt.callLater(() => still.scheduleUpdate()) }
    Connections { target: cv; function onPainted() { still.scheduleUpdate() } }
    ShaderEffect {
        anchors.fill: parent
        property var source: still
        property real swing: f.swing
        property real much: 0.085
        fragmentShader: Qt.resolvedUrl("../live/bend.frag.qsb")
        transform: Scale { origin.x: f.width / 2; xScale: f.facing }
    }
    Label {
        visible: f.named
        anchors.horizontalCenter: parent.horizontalCenter; y: f.height * 0.5 + 62 * f.big + 4
        rotation: -f.rotation
        text: f.name; color: "#e8fbff"; opacity: 0.72; font.pixelSize: 12; font.weight: Font.Medium; style: Text.Raised; styleColor: "#40001820"
    }
}
