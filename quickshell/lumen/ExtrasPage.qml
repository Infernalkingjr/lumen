import QtQuick
import QtQuick.Layouts

// Settings → Extras, and Settings → Weird things: everything that's off at first
ColumnLayout {
    id: page
    property bool weird: false
    readonly property bool searching: Lumen.settingsFind !== ""
    readonly property var here: Extras.list.filter(e => !!e.weird === weird)
    readonly property var groups: Extras.groups.filter(g => here.some(e => e.group === g.id))
    property string group: weird ? "" : "packs"
    spacing: 8
    Flow {
        visible: !page.searching && !page.weird
        Layout.fillWidth: true; Layout.bottomMargin: 4; spacing: 6
        PillButton { implicitHeight: 30; icon: "deployed_code"; text: "Packs"; primary: page.group === "packs"; onClicked: page.group = "packs" }
        Repeater { model: page.groups; PillButton { required property var modelData; implicitHeight: 30; icon: modelData.icon; text: modelData.name; primary: page.group === modelData.id; onClicked: page.group = modelData.id } }
    }
    Label { visible: !page.searching && page.weird; text: "All off until you turn one on. Nobody else sees them."; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.leftMargin: 4 }
    Repeater { model: !page.weird && (page.searching || page.group === "packs") ? Extras.packs : []; PackRow { required property var modelData; pack: modelData } }
    Repeater { model: page.searching || page.weird ? page.here : page.here.filter(e => e.group === page.group); ExtraRow { required property var modelData; extra: modelData } }
    Loader { active: page.weird && !page.searching && Extras.on("hiddenrooms"); visible: active; Layout.fillWidth: true; Layout.topMargin: 14; source: "extras/Rooms.qml" }
    Item { visible: page.searching; implicitHeight: 1 }
}
