import QtQuick
import ".."

Row {
    id: r
    property var piece
    readonly property bool shown: Phone.known && Phone.on && Phone.phone.connected && Phone.level >= 0
    spacing: 5
    Timer { running: r.piece?.live ?? true; interval: 120000; repeat: true; triggeredOnStart: true; onTriggered: Phone.check() }
    Icon { anchors.verticalCenter: parent.verticalCenter; name: "smartphone"; size: 15; filled: true; color: Phone.level <= 15 && !Phone.charging ? Theme.red : r.piece?.colourful ? Theme.green : Theme.subtext }
    Label { anchors.verticalCenter: parent.verticalCenter; text: Phone.levelText; font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
}
