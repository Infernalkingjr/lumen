import QtQuick
import QtQuick.Layouts

// A theme, one step at a time
SetRow {
    id: tp
    property string key
    readonly property int at: Lumen.themes.findIndex(t => t.id === Prefs.all[key])
    readonly property var th: Lumen.themes[at] ?? null
    function step(by) { const n = Lumen.themes.length; if (n) Prefs.set(key, Lumen.themes[at < 0 ? 0 : (at + by + n) % n].id) }
    IconButton { icon: "chevron_left"; onClicked: tp.step(-1) }
    Rectangle {
        implicitWidth: 170; implicitHeight: 32; radius: Theme.r(16)
        color: tp.th?.bg ?? Theme.surface2; border.width: 1; border.color: Theme.alpha(tp.th?.accent !== undefined ? Qt.color(tp.th.accent) : Theme.text, 0.5)
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 8
            Rectangle { implicitWidth: 10; implicitHeight: 10; radius: 5; color: tp.th?.accent ?? Theme.accent }
            Label { text: tp.th?.name ?? "Not there any more"; color: tp.th?.text ?? Theme.text; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; Layout.fillWidth: true }
        }
    }
    IconButton { icon: "chevron_right"; onClicked: tp.step(1) }
}
