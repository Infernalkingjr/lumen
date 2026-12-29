import QtQuick
import Quickshell

// The clock on the mantel is right
Shade {
    frag: "fireplace"
    property real minute: clock.date.getMinutes() / 60
    property real hour: (clock.date.getHours() % 12 + minute) / 12
    SystemClock { id: clock; precision: SystemClock.Minutes }
}
