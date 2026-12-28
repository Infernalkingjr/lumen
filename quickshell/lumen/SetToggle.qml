import QtQuick
import QtQuick.Layouts

SetRow {
    id: tg
    property string key
    Switch { on: Prefs.all[tg.key]; onToggled: Prefs.set(tg.key, !Prefs.all[tg.key]) }
}
