import QtQuick
import QtQuick.Layouts
import ".."

// A line for a file, and a place to drop one: FileSpot { about: "…"; onGiven: path => … }
RowLayout {
    id: s
    property string about
    property bool busy: false
    signal given(string path)
    function local(u) { u = String(u); return u.startsWith("file://") ? decodeURIComponent(u.slice(7)) : "" }
    spacing: 8
    Field {
        id: f
        Layout.fillWidth: true; about: s.about
        onEntered: if (text.trim()) s.given(text.trim())
        DropArea { anchors.fill: parent; onDropped: d => { const p = d.urls.map(s.local).find(p => p); if (p) { f.text = p; s.given(p) } } }
    }
    PillButton { icon: "folder_open"; text: "Open"; busy: s.busy; enabled: f.text.trim() !== ""; onClicked: s.given(f.text.trim()) }
}
