import QtQuick
import ".."
import "StudyRules.js" as Rules

// Days in a row with enough focus time. While today isn't there yet it's grey
BarBit {
    id: s
    readonly property int enough: Extras.opt("streak", "min")
    readonly property bool today: (FocusLog.days[FocusLog.today]?.min ?? 0) >= enough
    readonly property int run: Rules.streak(FocusLog.days, enough, FocusLog.today, Extras.opt("streak", "weekends"))
    icon: "local_fire_department"; tint: today ? Theme.yellow : Theme.muted; shown: true
    text: run + (run === 1 ? " day" : " days")
    taps: true; onTapped: { if (Extras.on("focusweek")) Extras.open("focusweek"); else Lumen.openMenu("focus") }
}
