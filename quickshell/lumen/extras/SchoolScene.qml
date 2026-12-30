import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "StudyRules.js" as Rules

// A scene for school: on a bit before the first class, and another one when the last is over. Once a day each, so what you change by hand stays
Scope {
    id: root
    property string at: ""           // the scene for school
    property string after: ""        // and for after it
    property var did: ({ day: "", what: [] })
    readonly property var today: Classes.list.filter(c => c.day === Classes.day)
    readonly property int from: today.length ? Math.min(...today.map(c => c.start)) - Extras.opt("schoolscene", "before") : -1
    readonly property int to: today.length ? Math.max(...today.map(c => c.end)) : -1
    readonly property string phase: !today.length || Classes.minute < from ? "" : Classes.minute < to ? "at" : Classes.minute < to + 120 ? "after" : ""
    onPhaseChanged: look()
    function keep() { kept.keep({ at: at, after: after, did: did }) }
    // it can be busy, or the screen locked: then a minute later
    Connections { target: Classes; function onMinuteChanged() { root.look() } }
    Component.onCompleted: look()
    function look() {
        const day = Rules.key(new Date()), had = did.day === day ? did.what : [], name = phase === "at" ? at : phase === "after" ? after : "";
        // after school only goes with school: not when Lumen starts in the evening
        if (!kept.ready || !phase || !name || had.includes(phase) || phase === "after" && !had.includes("at") || Sys.locked || Game.on || Scenes.busy || !Scenes.loaded) return;
        try { if (Scenes.find(name)) Scenes.use(name); did = { day: day, what: [...had, phase] }; keep() } catch (e) {}
    }
    Own { id: kept; name: "school-scene"; onRead: t => { const j = JSON.parse(t); root.at = Rules.line(j.at, 60); root.after = Rules.line(j.after, 60); if (Array.isArray(j.did?.what)) root.did = { day: Rules.line(j.did.day, 10), what: j.did.what.filter(w => w === "at" || w === "after") } } }
    LazyLoader {
        active: Extras.windows.includes("schoolscene")
        ExtraWindow {
            extra: "schoolscene"; title: "Scene for school"; implicitWidth: 520; implicitHeight: 440
            component Pick: Flow {
                id: f
                property string now
                signal picked(string name)
                Layout.fillWidth: true; spacing: 6
                PillButton { implicitHeight: 30; text: "None"; primary: f.now === ""; onClicked: f.picked("") }
                Repeater { model: Scenes.all.map(s => s.name); PillButton { required property string modelData; implicitHeight: 30; text: modelData; primary: f.now === modelData; onClicked: f.picked(modelData) } }
            }
            ColumnLayout {
                anchors.fill: parent; spacing: 12
                ToolHead { title: "Scene for school"; about: root.today.length ? "Today from " + Theme.time(new Date(2000, 0, 1, 0, Math.max(0, root.from))) + " to " + Theme.time(new Date(2000, 0, 1, 0, root.to)) : Classes.list.length ? "No classes today" : "It needs your timetable"; warn: !Classes.list.length
                           PillButton { visible: !Classes.list.length; text: "Timetable"; primary: true; onClicked: { Extras.setOn("timetable", true); Extras.open("timetable") } } }
                Label { text: "Before the first class"; font.weight: Font.DemiBold; Layout.topMargin: 6 }
                Pick { now: root.at; onPicked: n => { root.at = n; root.keep() } }
                Label { text: "When the last one is over"; font.weight: Font.DemiBold; Layout.topMargin: 10 }
                Pick { now: root.after; onPicked: n => { root.after = n; root.keep() } }
                Item { Layout.fillHeight: true }
                Label { text: "Once a day each. What you change by hand stays."; color: Theme.muted; font.pixelSize: Theme.px(11) }
            }
        }
    }
}
