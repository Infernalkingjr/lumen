import QtQuick
import QtQuick.Layouts
import ".."
import "StudyRules.js" as Rules

// What's there so far, and what the final has to be for the grade you want
ColumnLayout {
    id: p
    property int at: 0
    readonly property var c: School.grades[at] ?? null
    readonly property var r: c ? Rules.grade(c.parts.map(x => ({ got: Rules.percent(x.got), weight: Rules.percent(x.weight) ?? 0 })), c.final, c.want) : null
    readonly property color tone: !r || r.need === null ? Theme.text : r.need > 100 ? Theme.red : r.need > r.now ? Theme.yellow : Theme.green
    // changed in place, so the field that's typed in stays
    function put(change) { const l = School.grades.slice(); l[at] = Object.assign({}, l[at], change); School.putGrades(l) }
    function part(i, key, v) { const l = c.parts.map((x, k) => k === i ? Object.assign({}, x, { [key]: v }) : x); put({ parts: l }) }
    function add() { School.putGrades([...School.grades, { name: "New class", final: 20, want: 90, parts: [{ name: "Homework", got: "", weight: "20" }, { name: "Tests", got: "", weight: "60" }] }]); at = School.grades.length - 1 }
    spacing: 12
    ToolHead { title: "Grades"; about: p.c ? "A grade can be 88 or 17/20" : ""; PillButton { implicitHeight: 30; icon: "add"; text: "Class"; onClicked: p.add() } }
    Flow { visible: School.grades.length > 1; Layout.fillWidth: true; spacing: 6; Repeater { model: School.grades.length; PillButton { required property int index; implicitHeight: 28; text: School.grades[index]?.name ?? ""; primary: p.at === index; onClicked: p.at = index } } }
    Item {
        visible: !p.c; Layout.fillWidth: true; Layout.fillHeight: true
        ColumnLayout { anchors.centerIn: parent; spacing: 12; Label { text: "Put in your grades and how much each counts,\nand see what the final has to be"; horizontalAlignment: Text.AlignHCenter; color: Theme.subtext; Layout.alignment: Qt.AlignHCenter } PillButton { Layout.alignment: Qt.AlignHCenter; icon: "add"; text: "Add a class"; primary: true; onClicked: p.add() } }
    }
    Loader {
        active: p.c !== null; visible: active; Layout.fillWidth: true; Layout.fillHeight: true
        sourceComponent: ColumnLayout {
            spacing: 10
            RowLayout {
                spacing: 8
                Entry { Layout.preferredWidth: 220; most: 30; text: p.c?.name ?? ""; hint: "Class"; onTyped: t => p.put({ name: t }) }
                Item { Layout.fillWidth: true }
                PillButton { property bool sure: false; implicitHeight: 30; text: sure ? "Really?" : "Remove"; danger: sure; onClicked: { if (sure) { const i = p.at; p.at = Math.max(0, i - 1); School.putGrades(School.grades.filter((c, k) => k !== i)) } sure = !sure } }
            }
            RowLayout { spacing: 8; Label { text: "What"; Layout.fillWidth: true; Layout.leftMargin: 12; color: Theme.muted; font.pixelSize: Theme.px(11) } Label { text: "Your grade"; Layout.preferredWidth: 96; color: Theme.muted; font.pixelSize: Theme.px(11) } Label { text: "Counts, %"; Layout.preferredWidth: 126; color: Theme.muted; font.pixelSize: Theme.px(11) } }
            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: rows.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: rows
                    width: parent.width; spacing: 6
                    Repeater {
                        model: p.c?.parts.length ?? 0
                        RowLayout {
                            id: line
                            required property int index
                            readonly property var v: p.c?.parts[index] ?? { name: "", got: "", weight: "" }
                            spacing: 8
                            Entry { Layout.fillWidth: true; most: 40; text: line.v.name; hint: "Homework, test 1…"; onTyped: t => p.part(line.index, "name", t) }
                            Entry { Layout.preferredWidth: 96; most: 12; text: line.v.got; hint: "17/20"; wrong: text !== "" && Rules.percent(text) === null; onTyped: t => p.part(line.index, "got", t) }
                            Entry { Layout.preferredWidth: 86; most: 6; text: line.v.weight; hint: "20"; wrong: text !== "" && Rules.percent(text) === null; onTyped: t => p.part(line.index, "weight", t) }
                            IconButton { icon: "close"; onClicked: p.put({ parts: p.c.parts.filter((x, i) => i !== line.index) }) }
                        }
                    }
                    PillButton { implicitHeight: 30; icon: "add"; text: "Another grade"; onClicked: p.put({ parts: [...p.c.parts, { name: "", got: "", weight: "" }] }) }
                }
            }
            RowLayout {
                spacing: 10
                Label { text: "The final counts" } Entry { Layout.preferredWidth: 70; most: 5; text: String(p.c?.final ?? ""); wrong: Rules.percent(text) === null; onTyped: t => { const n = Rules.percent(t); if (n !== null) p.put({ final: n }) } } Label { text: "%, and I want" }
                Entry { Layout.preferredWidth: 70; most: 5; text: String(p.c?.want ?? ""); wrong: Rules.percent(text) === null; onTyped: t => { const n = Rules.percent(t); if (n !== null) p.put({ want: n }) } } Label { text: "% in the end"; Layout.fillWidth: true }
            }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 118; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.05)
                RowLayout {
                    anchors { fill: parent; leftMargin: 20; rightMargin: 20 } spacing: 24
                    ColumnLayout {
                        spacing: 0
                        Label { text: !p.r || p.r.need === null || p.r.now === null ? "–" : p.r.need <= 0 ? "Safe" : Rules.up(p.r.need) + "%"; color: p.tone; font.family: Theme.big; font.pixelSize: Theme.px(42); font.weight: Font.Bold }
                        Label { text: "on the final"; color: Theme.subtext; font.pixelSize: Theme.px(12) }
                    }
                    ColumnLayout {
                        spacing: 4; Layout.fillWidth: true
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; font.weight: Font.DemiBold
                                text: !p.r || p.r.now === null ? "Put in a grade first" : p.r.need === null ? "The final has to count something" : p.r.need <= 0 ? "You have " + p.c.want + "% whatever happens" : p.r.need > 100 ? "More than a full score. The best you can get is " + Rules.one(p.r.best) + "%" : "Then you end with " + p.c.want + "%" }
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; visible: (p.r?.now ?? null) !== null; color: Theme.subtext; font.pixelSize: Theme.px(12); text: p.r?.now != null ? "So far " + Rules.one(p.r.now) + "%, from " + Rules.one(p.r.weight) + "% of the grade" + (p.r.best !== null ? ". It can end between " + Rules.one(p.r.least) + "% and " + Rules.one(p.r.best) + "%" : "") : "" }
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; visible: !!p.r && p.r.now !== null && Math.abs(p.r.all - 100) > 0.01; color: Theme.yellow; font.pixelSize: Theme.px(11); text: p.r ? "It all adds up to " + Rules.one(p.r.all) + "%, not 100. It's worked out as if that's everything" : "" }
                    }
                }
            }
        }
    }
}
