import QtQuick
import QtQuick.Layouts

SetRow {
    id: ch
    property string key
    property var options
    SetChips { options: ch.options; value: Prefs.all[ch.key]; onPicked: v => Prefs.set(ch.key, v) }
}
