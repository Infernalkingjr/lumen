import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The battery stops charging before it's full, which keeps it healthy. UPower does it, and needs no password for that.
// Where exactly it stops is the laptop's own number, so that's what is said here
Scope {
    id: root
    property int stops: 0
    property bool full: false        // once to the top, until the charger is out
    readonly property bool on: Extras.on("chargestop")
    readonly property string sh: 'b=$(busctl --system --json=short call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower EnumerateDevices | jq -r ".data[0][]" | grep -m1 /battery_) || { echo none; exit; }; g() { busctl --system get-property org.freedesktop.UPower "$b" org.freedesktop.UPower.Device "$1" 2>/dev/null | cut -d" " -f2; }; [ "$(g ChargeThresholdSupported)" = true ] || { echo no; exit; }; [ "$(g ChargeThresholdEnabled)" = "$1" ] || busctl --system call org.freedesktop.UPower "$b" org.freedesktop.UPower.Device EnableChargeThreshold b "$1" >/dev/null 2>&1 || { echo refused; exit; }; echo "ok $(g ChargeEndThreshold)"'
    function tell(yes) { work.yes = yes; work.command = ["sh", "-c", sh, "sh", String(yes)]; work.running = true }
    Component.onCompleted: tell(true)
    // only when it's switched off: when Lumen itself stops, the battery goes on as it was
    Component.onDestruction: if (!on) Quickshell.execDetached(["sh", "-c", sh, "sh", "false"])
    Connections { target: Extras; function onAct(id, what) { if (id === "chargestop") { root.full = !root.full; root.said = false; root.tell(!root.full) } } }
    Connections { target: Battery; function onUnpluggedChanged() { if (Battery.unplugged && root.full) { root.full = false; root.tell(true) } } }
    property bool said: false
    Process {
        id: work
        property bool yes
        stdout: StdioCollector { id: out }
        onExited: {
            const t = out.text.trim().split(" "); if (root.said) return; root.said = true;
            if (t[0] !== "ok") { Action.show("battery_alert", t[0] === "none" ? "There's no battery" : t[0] === "no" ? "This laptop can't stop charging early" : "UPower didn't allow it"); return }
            root.stops = Number(t[1]) || 0; Action.show(yes ? "battery_status_good" : "battery_charging_full", yes ? root.stops > 0 && root.stops < 100 ? "Stops charging at " + root.stops + "%" : "Stops charging early" : "Charges to full, this once");
        }
    }
}
