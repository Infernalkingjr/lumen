import QtQuick
import QtQuick.Layouts

// A few extras that go together, turned on or off in one go. Each can still be clicked by itself
SetRow {
    id: row
    required property var pack
    readonly property var all: pack.has.map(id => Extras.get(id)).filter(e => e)
    readonly property int count: all.filter(e => is(e)).length
    function is(e) { return e.kind === "widget" ? Desktop.isOn(e.id) : Extras.on(e.id) }
    function put(e, v) { if (is(e) === v) return; if (e.kind === "widget") Desktop.setOn(e.id, v); else Extras.setOn(e.id, v) }
    icon: pack.icon; title: pack.name; about: pack.about
    where: "extras packs " + all.map(e => e.name).join(" ")
    Label { text: row.count + " of " + row.all.length + " on"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
    PillButton { visible: row.count > 0; implicitHeight: 30; text: "All off"; onClicked: { for (const e of row.all) row.put(e, false) } }
    PillButton { visible: row.count < row.all.length; implicitHeight: 30; primary: true; text: "All on"; onClicked: { for (const e of row.all) row.put(e, true) } }
    below: Flow {
        Layout.fillWidth: true; spacing: 6
        Repeater {
            model: row.all
            PillButton { required property var modelData; implicitHeight: 28; icon: modelData.icon; text: modelData.name; primary: row.is(modelData); onClicked: row.put(modelData, !row.is(modelData)) }
        }
    }
}
