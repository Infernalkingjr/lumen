import QtQuick
import Quickshell
import Quickshell.Services.UPower
import ".."

// Says once when the battery of a mouse, keyboard, headset or controller gets low
Scope {
    id: root
    property var said: ({})          // the ones it was said about, until they're charged
    readonly property var kinds: ({ [UPowerDeviceType.Mouse]: ["mouse", "Mouse"], [UPowerDeviceType.Keyboard]: ["keyboard", "Keyboard"], [UPowerDeviceType.Headset]: ["headset_mic", "Headset"], [UPowerDeviceType.Headphones]: ["headphones", "Headphones"], [UPowerDeviceType.GamingInput]: ["sports_esports", "Controller"], [UPowerDeviceType.Touchpad]: ["touchpad_mouse", "Touchpad"], [UPowerDeviceType.Pen]: ["stylus", "Pen"] })
    readonly property int low: Extras.opt("mouselow", "at")
    function look(d) {
        const k = kinds[d.type], p = Math.round(d.percentage * 100), id = d.nativePath || d.model; if (!k || !d.ready || p <= 0) return;
        if (p > low + 10 || d.state === UPowerDeviceState.Charging) { if (said[id]) { const o = Object.assign({}, said); delete o[id]; said = o } return }
        if (p > low || said[id]) return;
        said = Object.assign({}, said, { [id]: true });
        Notifs.note({ key: "low " + id, icon: k[0], title: k[1] + " at " + p + "%", text: (d.model ? d.model + " " : "It ") + "needs charging soon", seconds: 15 });
    }
    Instantiator { model: UPower.devices; Scope { id: dev; required property var modelData; readonly property string now: modelData.ready + " " + modelData.percentage + " " + modelData.state; onNowChanged: root.look(modelData); Component.onCompleted: root.look(modelData) } }
    onLowChanged: { for (const d of UPower.devices.values) look(d) }
}
