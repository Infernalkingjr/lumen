import QtQuick
import ".."

// What the phone is doing here right now. A click ends it
BarBit {
    id: b
    property var live: []
    readonly property var names: ({ touchpad: ["touch_app", "Touchpad"], screen: ["add_to_queue", "Phone screen"], camera: ["videocam", "Phone camera"] })
    shown: live.length > 0; taps: true; tint: Theme.green
    icon: names[live[0]?.what]?.[0] ?? "smartphone"; text: live.map(l => names[l.what]?.[1] ?? "").filter(Boolean).join(", ")
    onTapped: { live = []; end.ask(["stop"]) }
    PhoneDo { id: look; onSaid: j => b.live = Array.from(j.live ?? []).filter(l => b.names[l?.what]) }
    PhoneDo { id: end; onSaid: j => look.ask(["status"]) }
    Timer { interval: 6000; repeat: true; triggeredOnStart: true; running: !Sys.locked && b.piece?.live !== false; onTriggered: look.ask(["status"]) }
}
