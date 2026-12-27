import QtQuick

// The big stacked clock: hours over minutes, in two shades of one colour. After Pixie SDDM.
Item {
    id: clock
    required property var look
    required property date now
    readonly property real s: look.s
    readonly property string time: {
        const h = look.clock12 ? now.getHours() % 12 || 12 : now.getHours()
        return String(h).padStart(2, "0") + String(now.getMinutes()).padStart(2, "0")
    }
    implicitWidth: 260 * s; implicitHeight: 414 * s
    Repeater {
        model: 4
        Text {
            required property int index
            x: (index % 2) * 130 * clock.s; y: Math.floor(index / 2) * 207 * clock.s
            width: 130 * clock.s; height: 207 * clock.s
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: clock.time[index]
            color: index < 2 ? clock.look.strong : clock.look.pale
            font { family: clock.look.fontName; pixelSize: 200 * clock.s; weight: Font.Medium }
        }
    }
}
