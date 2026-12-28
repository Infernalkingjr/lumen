import QtQuick
import QtQuick.Layouts

// Scenes in Studio: save the desktop as it is, switch, and pick what each one changes.
Flickable {
    id: page
    contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
    property string said: ""
    property bool wrong: false
    function run(f) { try { f(); said = "" } catch (e) { said = e.message[0].toUpperCase() + e.message.slice(1); wrong = true } }
    Connections { target: Scenes; function onNote(text, bad) { page.said = text; page.wrong = bad } }
    Component.onCompleted: Lumen.makeThumbs()

    ColumnLayout {
        id: col
        width: page.width
        spacing: 10
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Label { text: "Scenes"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.fillWidth: true }
            PillButton { text: "Add a friend's"; icon: "content_paste"; onClicked: Scenes.paste() }
        }
        Label { text: "Your whole desktop in one go: theme, wallpaper, island, widgets and open apps. Super+Z shows them anywhere."
                color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        AddBox { Layout.fillWidth: true; implicitHeight: 40; size: Theme.px(13); hint: "Name your desktop as it is now, and press Enter to save it"; most: 80; onAdd: t => page.run(() => Scenes.save(t)) }
        Label { visible: text !== ""; text: page.said || (Scenes.bad ? "scenes.json can't be read. It's put aside when you save a scene" : ""); color: page.wrong || Scenes.bad ? Theme.red : Theme.subtext
                font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        OptionRow { visible: Scenes.undoing !== ""; icon: "history"; text: Scenes.undoing
                    PillButton { text: "Undo"; icon: "undo"; onClicked: page.run(() => Scenes.undo()) } }
        OptionRow { visible: Scenes.inReady !== null && Scenes.mine !== null; icon: "home"; text: Scenes.mineName
                    PillButton { text: "Go back"; icon: "undo"; primary: true; onClicked: page.run(() => Scenes.use(Scenes.mineName)) } }
        GridLayout {
            Layout.fillWidth: true
            columns: 2; columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: Scenes.list
                SceneCard { required property var modelData; scene: modelData; onRun: f => page.run(f); Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999 }
            }
            Item { visible: Scenes.list.length === 1; Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999 }
        }
        Label { visible: Scenes.offers.length > 0; text: "Ready to use"; font.pixelSize: Theme.px(17); font.weight: Font.Bold; Layout.topMargin: 10; Layout.fillWidth: true }
        Label { visible: Scenes.offers.length > 0; text: "Each has its own colours, moving wallpaper, fonts and widgets. Your windows stay where they are, and your own desktop is kept."
                color: Theme.subtext; font.pixelSize: Theme.px(12); wrapMode: Text.Wrap; Layout.fillWidth: true }
        GridLayout {
            Layout.fillWidth: true
            columns: 2; columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: Scenes.offers
                ReadyCard { required property var modelData; scene: modelData; onRun: f => page.run(f); Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999 }
            }
        }
    }
}
