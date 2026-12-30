import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import ".."
import "StudyRules.js" as Rules

// A picture of yours from this day in an earlier year. It looks through Pictures once a day, and only reads names and dates
ColumnLayout {
    id: w
    readonly property string day: Qt.formatDate(clock.date, "MM-dd")
    property var list: []            // [{ path, year }]
    property bool ready: false
    property int at: 0
    readonly property var p: list.length ? list[at % list.length] : null
    readonly property bool seen: !Desktop.covered
    property string had: ""
    function look() { if (seen && had !== day && !proc.running) { had = day; proc.running = true } }
    onDayChanged: look()
    onSeenChanged: look()
    Component.onCompleted: look()
    SystemClock { id: clock; precision: SystemClock.Hours }
    Process { id: proc; command: ["nice", "python3", "-I", Quickshell.shellDir + "/extras/school.py", "photos", w.day, String(clock.date.getFullYear()), Lumen.home + "/Pictures"]; stdout: StdioCollector { id: said } onExited: { try { w.list = JSON.parse(said.text).photos } catch (e) { w.list = [] } w.at = 0; w.ready = true } }
    spacing: 8
    RowLayout { Layout.fillWidth: true; WidgetTitle { icon: "photo_library"; text: w.p ? (clock.date.getFullYear() - w.p.year === 1 ? "A year ago today" : clock.date.getFullYear() - w.p.year + " years ago today") : "This day"; Layout.fillWidth: true } Label { visible: w.list.length > 1; text: (w.at % w.list.length + 1) + " of " + w.list.length; font.pixelSize: 11; color: Theme.subtext } }
    ClippingRectangle {
        visible: w.p !== null; Layout.fillWidth: true; implicitHeight: 190; radius: Theme.r(14); color: Theme.alpha(Theme.text, 0.06)
        Image { id: pic; anchors.fill: parent; source: w.p ? "file://" + w.p.path.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; autoTransform: true; sourceSize.width: 640 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => { if (e.button === Qt.RightButton || w.list.length < 2) Quickshell.execDetached(["xdg-open", w.p.path]); else w.at++ } }
    }
    Label { visible: w.ready && !w.p; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "No picture from this day in earlier years"; color: Theme.subtext; font.pixelSize: 12 }
}
