import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import ".."
import "StudyRules.js" as Rules

// The end of the day, one step after the other: save, tidy, good night. Nothing is closed or thrown away without a click
ExtraWindow {
    id: win
    extra: "goodnight"; title: "Good night"; implicitWidth: 480; implicitHeight: 560
    property int step: 0
    property bool asked: false       // the windows were asked to close
    readonly property var wins: Hyprland.toplevels.values.filter(t => Hidden.app(t) && !Hidden.app(t).startsWith("org.quickshell"))
    property var down: []            // today's downloads
    readonly property var due: School.soon.filter(w => w.day > School.today || !w.test)
    // like clicking its x: an app with something unsaved asks first
    function shut(t) { if (Hidden.ok(t.address)) Lumen.dispatch(`hl.dsp.window.close({ window = "address:0x${t.address}" })`) }
    Process { running: true; command: ["find", Lumen.home + "/Downloads", "-maxdepth", "1", "-mindepth", "1", "-daystart", "-mtime", "0", "-not", "-name", ".*", "-printf", "%f\\n"]; stdout: StdioCollector { onStreamFinished: win.down = text.split("\n").filter(x => x) } }
    component Head: ColumnLayout { property string big; property string small; spacing: 2; Layout.fillWidth: true; Label { text: parent.big; font.family: Theme.big; font.pixelSize: Theme.px(32); font.weight: Font.Bold } Label { text: parent.small; color: Theme.subtext; Layout.fillWidth: true; wrapMode: Text.Wrap } }
    component Lines: ListView {
        id: l
        property string icon
        property bool closes: false
        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: r
            required property var modelData
            width: ListView.view.width; height: 40; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.045)
            Icon { visible: !l.closes; x: 12; anchors.verticalCenter: parent.verticalCenter; name: l.icon; size: 18; color: Theme.subtext }
            Image { visible: l.closes; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; sourceSize: Qt.size(40, 40); source: l.closes ? Hidden.icon(Hidden.app(r.modelData)) : "" }
            Label { anchors { left: parent.left; right: parent.right; leftMargin: 42; rightMargin: l.closes ? 44 : 12; verticalCenter: parent.verticalCenter } text: l.closes ? r.modelData.title || Hidden.name(r.modelData) : r.modelData }
            IconButton { visible: l.closes; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } implicitWidth: 26; implicitHeight: 26; iconSize: 15; icon: "close"; onClicked: win.shut(r.modelData) }
        }
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 14
        Row { spacing: 6; Repeater { model: 3; Rectangle { required property int index; width: index === win.step ? 26 : 10; height: 6; radius: 3; color: index <= win.step ? Theme.accent : Theme.alpha(Theme.text, 0.15); Behavior on width { NumberAnimation { duration: Theme.ms(200) } } } } }
        ColumnLayout {
            visible: win.step === 0; spacing: 12; Layout.fillWidth: true; Layout.fillHeight: true
            Head { big: "Save"; small: !win.wins.length ? "Every window is closed" : win.asked ? "These are still open. One of them may be asking you something" : win.wins.length === 1 ? "One window is open" : win.wins.length + " windows are open" }
            Lines { closes: true; model: win.wins }
            PillButton { visible: win.wins.length > 0; implicitHeight: 34; text: "Close them all"; onClicked: { win.asked = true; for (const t of win.wins.slice()) win.shut(t) } }
        }
        ColumnLayout {
            visible: win.step === 1; spacing: 12; Layout.fillWidth: true; Layout.fillHeight: true
            Head { big: "Tidy"; small: win.down.length ? "Downloaded today. Does it have a better place?" : "Nothing new in Downloads" }
            Lines { icon: "draft"; model: win.down }
            PillButton { visible: win.down.length > 0; implicitHeight: 34; icon: "folder_open"; text: "Open Downloads"; onClicked: Quickshell.execDetached(["xdg-open", Lumen.home + "/Downloads"]) }
        }
        ColumnLayout {
            visible: win.step === 2; spacing: 12; Layout.fillWidth: true; Layout.fillHeight: true
            Head { big: "Good night"; small: win.due.length ? "For tomorrow:" : "Nothing is due tomorrow" }
            Lines { icon: "assignment"; model: win.due.map(w => (w.test ? "Test: " : "") + (w.subject ? w.subject + ", " : "") + w.text) }
            RowLayout {
                spacing: 8
                PillButton { visible: Extras.on("alarm"); implicitHeight: 40; icon: "alarm"; text: "Alarm"; onClicked: Extras.open("alarm") }
                Item { Layout.fillWidth: true }
                PillButton { implicitHeight: 40; icon: "bedtime"; text: "Sleep"; onClicked: { Extras.shut("goodnight"); Lumen.exec("systemctl suspend") } }
                PillButton { implicitHeight: 40; icon: "power_settings_new"; text: "Shut down"; primary: true; onClicked: { Extras.shut("goodnight"); Lumen.exec("systemctl poweroff") } }
            }
        }
        RowLayout { visible: win.step < 2 || win.step > 0; PillButton { visible: win.step > 0; text: "Back"; onClicked: win.step-- } Item { Layout.fillWidth: true } PillButton { visible: win.step < 2; text: "Next"; primary: true; onClicked: win.step++ } }
    }
}
