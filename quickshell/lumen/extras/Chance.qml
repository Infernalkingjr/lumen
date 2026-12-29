import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import ".."

ExtraWindow {
    id: w
    extra: "chance"; title: "Chance"; implicitWidth: 420; implicitHeight: 480
    property string tab: "ball"
    // the answers are ours, half yes, a quarter no
    readonly property var answers: ["Yes", "Yes, and soon", "Looks good", "Of course", "Go for it", "I'd bet on it", "Better than you think", "Without a doubt", "Ask me later", "Can't see it yet", "Ask someone who knows you", "Sleep on it", "No", "Not this time", "I wouldn't", "Don't count on it"]
    property int said: -1
    property bool heads: true
    property var dice: [3, 5]
    property bool busy: false
    property int times: 0
    function go() { if (busy) return; busy = true; times++; if (tab === "ball") { said = -1; shake.restart() } else if (tab === "coin") { heads = Math.random() < 0.5; flip.restart() } else { dice = dice.map(() => 1 + Math.floor(Math.random() * 6)); roll.restart() } }
    onTabChanged: { shake.stop(); flip.stop(); roll.stop(); busy = false; ball.dx = 0; ball.dy = 0 }
    Item {
        anchors.fill: parent; focus: true
        Keys.onSpacePressed: w.go()
        Keys.onReturnPressed: w.go()
        SetChips { id: chips; anchors.horizontalCenter: parent.horizontalCenter; options: [{ v: "ball", name: "8 ball" }, { v: "coin", name: "Coin" }, { v: "dice", name: "Dice" }]; value: w.tab; onPicked: v => w.tab = v }
        Item {
            id: stage
            anchors { fill: parent; topMargin: 50; bottomMargin: 44 }
            // ---------- the ball ----------
            Item {
                id: ball
                property real dx: 0
                property real dy: 0
                visible: w.tab === "ball"; anchors.centerIn: parent; anchors.horizontalCenterOffset: dx; anchors.verticalCenterOffset: dy; width: 290; height: 290; rotation: dx * 0.25
                Canvas {
                    anchors.fill: parent
                    onPaint: { const c = getContext("2d"); c.reset(); let g = c.createRadialGradient(105, 80, 10, 145, 145, 150); g.addColorStop(0, "#54565e"); g.addColorStop(0.35, "#23242a"); g.addColorStop(0.85, "#0b0b0e"); g.addColorStop(1, "#1d1e24"); c.fillStyle = g; c.beginPath(); c.arc(145, 145, 142, 0, 6.2832); c.fill();
                               g = c.createLinearGradient(0, 18, 0, 90); g.addColorStop(0, "rgba(255,255,255,0.42)"); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.beginPath(); c.ellipse(62, 12, 150, 76); c.fill();
                               g = c.createLinearGradient(80, 80, 210, 210); g.addColorStop(0, "#050507"); g.addColorStop(1, "#4a4c55"); c.fillStyle = g; c.beginPath(); c.arc(145, 152, 74, 0, 6.2832); c.fill(); g = c.createRadialGradient(145, 160, 10, 145, 152, 69); g.addColorStop(0, "#14205c"); g.addColorStop(1, "#050818"); c.fillStyle = g; c.beginPath(); c.arc(145, 152, 69, 0, 6.2832); c.fill() }
                }
                Item {       // the die floating up in the ink
                    x: 77; y: 84; width: 136; height: 136; opacity: w.said >= 0 ? 1 : 0; scale: w.said >= 0 ? 1 : 0.7; rotation: (w.times * 47) % 16 - 8
                    Behavior on opacity { NumberAnimation { duration: w.said >= 0 ? Theme.ms(900) : 0 } }
                    Behavior on scale { NumberAnimation { duration: w.said >= 0 ? Theme.ms(900) : 0; easing.type: Easing.OutCubic } }
                    Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; ShapePath { fillColor: "#2f49b8"; strokeColor: "#5f78e0"; strokeWidth: 1.5; joinStyle: ShapePath.RoundJoin; startX: 10; startY: 30; PathLine { x: 126; y: 30 } PathLine { x: 68; y: 128 } PathLine { x: 10; y: 30 } } }
                    Text { x: 34; y: 34; width: 68; height: 52; text: w.answers[w.said] ?? ""; color: "#e8edff"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.Fit; minimumPixelSize: 9; lineHeight: 0.95 }
                }
                Text { visible: w.said < 0 && w.times === 0; anchors.centerIn: parent; anchors.verticalCenterOffset: 7; text: "8"; color: "#dfe3f2"; font.family: "Inter"; font.pixelSize: 84; font.weight: Font.Bold }
            }
            SequentialAnimation {
                id: shake
                SequentialAnimation { loops: 4; NumberAnimation { target: ball; property: "dx"; to: 26; duration: 65 } NumberAnimation { target: ball; property: "dy"; to: -12; duration: 40 } NumberAnimation { target: ball; property: "dx"; to: -26; duration: 85 } NumberAnimation { target: ball; property: "dy"; to: 8; duration: 40 } }
                ParallelAnimation { NumberAnimation { target: ball; property: "dx"; to: 0; duration: 260; easing.type: Easing.OutBack } NumberAnimation { target: ball; property: "dy"; to: 0; duration: 260; easing.type: Easing.OutBack } }
                PauseAnimation { duration: 350 }
                ScriptAction { script: { w.said = Math.floor(Math.random() * w.answers.length); w.busy = false } }
            }
            // ---------- the coin ----------
            Item {
                id: coin
                property real turn: 0
                property real up: 0
                readonly property bool face: Math.cos(turn * Math.PI / 180) >= 0       // which side is towards you
                visible: w.tab === "coin"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height / 2 - 95 - up; width: 190; height: 190
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 202 + coin.up - height / 2; width: 160 - coin.up * 0.5; height: width; radius: width / 2; antialiasing: true; transform: Scale { origin.y: (160 - coin.up * 0.5) / 2; yScale: 0.08 } color: "#000000"; opacity: 0.28 - coin.up * 0.0012 }
                Item {
                    anchors.fill: parent
                    transform: Scale { origin.y: 95; yScale: Math.max(0.045, Math.abs(Math.cos(coin.turn * Math.PI / 180))) }
                    Canvas {
                        id: metal
                        anchors.fill: parent
                        property bool face: coin.face
                        onFaceChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset(); let g = c.createLinearGradient(20, 0, 170, 190); g.addColorStop(0, "#f8e2a0"); g.addColorStop(0.5, "#d3a245"); g.addColorStop(1, "#8d6220"); c.fillStyle = g; c.beginPath(); c.arc(95, 95, 94, 0, 6.2832); c.fill();
                            c.strokeStyle = "rgba(90,58,14,0.55)"; c.lineWidth = 1; for (let i = 0; i < 120; i++) { const a = i / 120 * 6.2832; c.beginPath(); c.moveTo(95 + Math.cos(a) * 89, 95 + Math.sin(a) * 89); c.lineTo(95 + Math.cos(a) * 94, 95 + Math.sin(a) * 94); c.stroke() }
                            g = c.createLinearGradient(170, 180, 20, 10); g.addColorStop(0, "#f3d88e"); g.addColorStop(0.6, "#dcb055"); g.addColorStop(1, "#b98634"); c.fillStyle = g; c.beginPath(); c.arc(95, 95, 80, 0, 6.2832); c.fill();
                            // heads is an owl, tails is a leaf, both pressed in
                            for (const [d, f] of [[1.4, "rgba(255,243,205,0.85)"], [0, "#8f6523"]]) {
                                c.save(); c.translate(95 + d, 95 + d); c.fillStyle = f; c.strokeStyle = f; c.lineCap = "round";
                                if (metal.face) { c.lineWidth = 4; c.beginPath(); c.moveTo(-30, -44); c.quadraticCurveTo(-24, -34, 0, -34); c.quadraticCurveTo(24, -34, 30, -44); c.bezierCurveTo(40, -16, 40, 26, 0, 48); c.bezierCurveTo(-40, 26, -40, -16, -30, -44); c.closePath(); c.stroke(); for (const s of [-1, 1]) { c.beginPath(); c.arc(s * 14, -12, 11, 0, 6.2832); c.stroke(); c.beginPath(); c.arc(s * 14, -12, 4, 0, 6.2832); c.fill() } c.beginPath(); c.moveTo(-5, -1); c.lineTo(5, -1); c.lineTo(0, 9); c.closePath(); c.fill(); c.lineWidth = 3; for (const [x, y] of [[-14, 18], [0, 18], [14, 18], [-7, 28], [7, 28]]) { c.beginPath(); c.arc(x, y - 3, 5, 0.3, 2.84); c.stroke() } }
                                else { c.lineWidth = 4; c.beginPath(); c.moveTo(0, 52); c.lineTo(0, -40); c.stroke(); c.beginPath(); c.moveTo(0, -48); c.bezierCurveTo(40, -24, 40, 20, 0, 38); c.bezierCurveTo(-40, 20, -40, -24, 0, -48); c.closePath(); c.stroke(); c.lineWidth = 3; for (const y of [-20, -3, 14]) for (const s of [-1, 1]) { c.beginPath(); c.moveTo(0, y + 8); c.lineTo(s * 21, y - 6); c.stroke() } }
                                c.restore();
                            }
                        }
                    }
                }
            }
            SequentialAnimation {
                id: flip
                ParallelAnimation {
                    NumberAnimation { target: coin; property: "turn"; from: coin.turn % 360; to: 1800 + (w.heads ? 0 : 180); duration: 1050; easing.type: Easing.OutQuad }
                    SequentialAnimation { NumberAnimation { target: coin; property: "up"; to: 86; duration: 480; easing.type: Easing.OutQuad } NumberAnimation { target: coin; property: "up"; to: 0; duration: 480; easing.type: Easing.InQuad } NumberAnimation { target: coin; property: "up"; to: 10; duration: 60 } NumberAnimation { target: coin; property: "up"; to: 0; duration: 80 } }
                }
                ScriptAction { script: w.busy = false }
            }
            // ---------- the dice ----------
            Repeater {
                model: w.tab === "dice" ? w.dice.length : 0
                Item {
                    id: die
                    required property int index
                    readonly property int n: rolling.shown || w.dice[index]
                    readonly property real k: roll.at
                    readonly property real gap: w.dice.length > 2 ? 116 : 138
                    readonly property real s: w.dice.length > 2 ? 96 : 116
                    x: stage.width / 2 + (index - (w.dice.length - 1) / 2) * gap - s / 2 + (1 - k) * (index % 2 ? 190 : -190); y: stage.height / 2 - s / 2 - Math.abs(Math.sin(k * 9.42)) * (1 - k) * 130 + [6, -8, 4][index]
                    width: s; height: s; rotation: (1 - k) * (index % 2 ? 540 : -480) + [-7, 9, -4][index] + (w.times * 31 + index * 17) % 13 - 6
                    QtObject { id: rolling; readonly property int shown: roll.running && die.k < 0.86 ? 1 + (Math.floor(die.k * 14) * 5 + die.index * 2) % 6 : 0 }
                    Rectangle {
                        anchors.fill: parent; radius: parent.s * 0.2; antialiasing: true; gradient: Gradient { GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#dcdcd6" } }
                        layer.enabled: true; layer.samples: 4; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.45; shadowBlur: 0.6; shadowVerticalOffset: 5 }
                        Repeater { model: ({ 1: [4], 2: [2, 6], 3: [2, 4, 6], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8] })[die.n]; Rectangle { required property int modelData; width: die.s * (die.n === 1 ? 0.24 : 0.17); height: width; radius: width / 2; x: die.s * (0.25 + 0.25 * (modelData % 3)) - width / 2; y: die.s * (0.25 + 0.25 * Math.floor(modelData / 3)) - height / 2; gradient: Gradient { GradientStop { position: 0; color: die.n === 1 ? "#8f1620" : "#0c0c10" } GradientStop { position: 1; color: die.n === 1 ? "#d9343f" : "#3a3a42" } } } }
                    }
                }
            }
            SequentialAnimation { id: roll; property real at: 1; NumberAnimation { target: roll; property: "at"; from: 0; to: 1; duration: 950; easing.type: Easing.OutCubic } ScriptAction { script: w.busy = false } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: w.go() }
        }
        Label {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 } visible: !(w.tab === "dice")
            text: w.tab === "ball" ? (w.said < 0 && w.times === 0 ? "Think of a question and click" : "") : w.busy ? "" : w.times ? (w.heads ? "Heads" : "Tails") : "Click it"; color: w.tab === "coin" && w.times && !w.busy ? Theme.text : Theme.subtext; font.pixelSize: w.tab === "coin" ? 17 : 13; font.weight: Font.DemiBold
        }
        Row {
            visible: w.tab === "dice"; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } spacing: 12
            IconButton { icon: "remove"; enabled: w.dice.length > 1; opacity: enabled ? 1 : 0.3; onClicked: w.dice = w.dice.slice(0, -1) }
            Label { anchors.verticalCenter: parent.verticalCenter; text: roll.running ? " " : String(w.dice.reduce((a, b) => a + b, 0)); font.pixelSize: 20; font.weight: Font.Bold; width: 40; horizontalAlignment: Text.AlignHCenter }
            IconButton { icon: "add"; enabled: w.dice.length < 3; opacity: enabled ? 1 : 0.3; onClicked: w.dice = [...w.dice, 1 + Math.floor(Math.random() * 6)] }
        }
    }
}
