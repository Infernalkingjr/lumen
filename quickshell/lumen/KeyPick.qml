import QtQuick
import QtQuick.Layouts
import "BindRules.js" as Rules

// A key as an option of an extra: what it is, a new one by pressing it, and what's in the way
RowLayout {
    id: pick
    required property string extra
    required property var opt
    property string note: ""
    readonly property string now: Extras.opt(extra, opt.key) ?? ""
    readonly property string bad: note || Binds.trouble["x-" + extra + "-" + opt.key] || ""
    spacing: 8
    KeyCaps { visible: pick.now !== "" && !grab.on; key: pick.now; opacity: pick.bad && !pick.note ? 0.5 : 1 }
    Label {
        Layout.fillWidth: true; font.pixelSize: Theme.px(11); color: pick.bad && !grab.on ? Theme.red : Theme.subtext
        text: grab.on ? "Press it now" : pick.bad || (pick.now === "" ? "No key" : "")
    }
    KeyGrab { id: grab; onPicked: k => { const t = Binds.taken(k); if (t) pick.note = Rules.name(k) + " already does: " + Binds.what(t); else Extras.set(pick.extra, pick.opt.key, k) } onRefused: w => pick.note = w }
    PillButton { implicitHeight: 28; text: grab.on ? "Cancel" : "Change"; onClicked: if (grab.on) grab.stop(); else { pick.note = ""; grab.start() } }
    PillButton { implicitHeight: 28; visible: pick.now !== "" && !grab.on; icon: "close"; onClicked: { pick.note = ""; Extras.set(pick.extra, pick.opt.key, "") } }
}
