import QtQuick
import ".."
import "StudyRules.js" as Rules

BarBit {
    readonly property var t: School.nextTest
    readonly property int days: t ? Rules.until(t.day, School.today) : 0
    icon: "quiz"; tint: days < 3 ? Theme.yellow : Theme.accent; most: 200
    text: t ? (t.subject ? t.subject + " test" : t.text) + (days > 1 ? " in " : " ") + Rules.away(days) : ""
    taps: true; onTapped: { if (!Extras.on("homework")) Extras.setOn("homework", true); Extras.open("homework") }
}
