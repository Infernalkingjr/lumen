import QtQuick

// A drawing out of strokes: [ink, width, x, y, x, y, …] each, on 400 x 300. The forum's own colours, so it looks the same there.
Rectangle {
    id: d
    property var strokes: []
    readonly property var inks: ["#e8e6e0", "#e0604c", "#e0a53c", "#5fae6e", "#5b8def", "#a57bd8"]
    color: "#1b1d22"; radius: Theme.r(14); clip: true
    onStrokesChanged: paper.requestPaint()
    Canvas {
        id: paper
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"), k = width / 400;
            g.reset(); g.scale(k, k); g.lineCap = "round"; g.lineJoin = "round";
            for (const s of d.strokes) {
                g.strokeStyle = d.inks[s[0]] ?? d.inks[0]; g.lineWidth = s[1] * 3; g.beginPath(); g.moveTo(s[2], s[3]);
                if (s.length === 4) g.lineTo(s[2] + 0.1, s[3]);
                for (let i = 4; i < s.length; i += 2) g.lineTo(s[i], s[i + 1]);
                g.stroke();
            }
        }
    }
}
