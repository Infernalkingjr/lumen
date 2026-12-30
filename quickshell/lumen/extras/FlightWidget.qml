import QtQuick
import QtQuick.Layouts
import ".."

// Where a flight is right now, as its own radio says it. No account, and no times: nobody gives those away
ColumnLayout {
    id: w
    readonly property string call: Extras.opt("flight", "call").trim()
    property var f: null
    property string problem: ""
    readonly property bool live: !Desktop.covered && !Sys.locked && call !== ""
    readonly property bool metric: Extras.opt("flight", "units") === "metric"
    spacing: 8
    onCallChanged: { f = null; problem = ""; soon.restart() }
    Timer { id: soon; interval: 500; onTriggered: if (w.live && !ask.ask(["flight", w.call])) restart() }
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: w.live; onTriggered: ask.ask(["flight", w.call]) }
    Asks { id: ask; onSaid: j => { w.problem = j.error ?? ""; if (!j.error) w.f = j } }
    WidgetTitle { icon: "flight"; text: w.call ? w.call.toUpperCase() : "Flight"; Layout.fillWidth: true }
    Label { visible: text !== ""; color: Theme.subtext; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true
            text: !w.call ? "Type its call sign in Settings, Extras, Widgets, like KAL081" : w.problem && !w.f ? w.problem : !w.f ? "Looking for it" : !w.f.up ? "Not in the air, or where nobody hears it" : "" }
    RowLayout {
        visible: w.f?.up === true; spacing: 14; Layout.fillWidth: true; opacity: w.problem ? 0.5 : 1
        Rectangle { implicitWidth: 54; implicitHeight: 54; radius: 27; color: Theme.alpha(Theme.accent, 0.14); Icon { anchors.centerIn: parent; name: w.f?.ground ? "flight_land" : "flight"; filled: true; size: 28; color: Theme.accent; rotation: w.f?.ground ? 0 : w.f?.track ?? 0 } }
        ColumnLayout {
            spacing: 1; Layout.fillWidth: true
            Label { font.pixelSize: 17; font.weight: Font.DemiBold; Layout.fillWidth: true
                    text: w.f?.ground ? "On the ground" : w.f?.feet == null ? "In the air" : (w.metric ? Math.round(w.f.feet * 0.3048 / 10) * 10 + " m" : w.f.feet + " ft") + " up" }
            Label { color: Theme.subtext; font.pixelSize: 12; Layout.fillWidth: true
                    text: [w.f?.knots != null ? Math.round(w.f.knots * (w.metric ? 1.852 : 1)) + (w.metric ? " km/h" : " knots") : "", w.f?.climb > 300 ? "climbing" : w.f?.climb < -300 ? "coming down" : "", w.f?.type ?? ""].filter(x => x).join(", ") }
        }
    }
}
