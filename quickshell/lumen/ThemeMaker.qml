import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "ThemeRules.js" as Rules
import "extras/palette.js" as Palette

// Make a theme, or change one of your own. The whole island wears it while you do.
ColumnLayout {
    id: root
    property var from                // the theme it starts from
    readonly property string theirs: from?.made ? from.id : ""   // changing this one, not making a new one
    signal done()
    spacing: 12

    property var t: Rules.start(from)
    property string key: "accent"
    property bool sure: false
    property string problem
    readonly property string warning: Rules.warning(t)
    onTChanged: Theme.preview(t)
    Component.onCompleted: Theme.preview(t)
    Component.onDestruction: Theme.endPreview()

    function save() {
        if (saver.running) return;
        problem = "";
        saver.command = [Lumen.bin, "theme", "save"].concat(theirs ? [theirs] : []);
        saver.running = true;
        saver.write(JSON.stringify(Object.assign({}, t, { name: name.text.trim() || "My theme" })) + "\n");
        saver.stdinEnabled = false;
    }
    Process {
        id: saver
        stdinEnabled: true
        stdout: StdioCollector { id: savedId }
        stderr: StdioCollector { id: savedErr }
        onExited: code => {
            stdinEnabled = true;
            if (code !== 0) { root.problem = savedErr.text.trim().replace(/^lumen: /, "") || "It couldn't be saved"; return }
            Theme.keep();            // no flash of the old one until the new file is there
            Lumen.listThemes(); Lumen.setTheme(savedId.text.trim());
            root.done();
        }
    }

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        IconButton { icon: "arrow_back"; onClicked: root.done() }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 36; radius: Theme.r(18); color: Theme.alpha(Theme.text, 0.07)
            TextInput {
                id: name
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                verticalAlignment: TextInput.AlignVCenter
                text: root.theirs ? root.from.name : ""
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14); font.weight: Font.DemiBold
                selectionColor: Theme.accent; selectedTextColor: Theme.accentFg; selectByMouse: true
                maximumLength: 40; clip: true
                Component.onCompleted: forceActiveFocus()
                onAccepted: root.save()
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !name.text; text: "Name your theme"; color: Theme.muted; font: name.font }
            }
        }
        PillButton {
            visible: root.theirs !== ""
            text: root.sure ? "Really delete it?" : "Delete"; danger: root.sure
            onClicked: { if (!root.sure) { root.sure = true; return } Lumen.removeTheme(root.theirs); root.done() }
        }
        PillButton { text: "Save"; icon: "check"; primary: true; busy: saver.running; onClicked: root.save() }
    }

    // three extras: colours that go together, the ones in a picture, and sliders for the mood
    readonly property bool thinks: Extras.on("surprise")
    readonly property bool looks: Extras.on("phototheme")
    RowLayout {
        visible: root.thinks || root.looks || root.moody
        Layout.fillWidth: true; spacing: 8
        PillButton { visible: root.thinks; icon: "casino"; text: "Surprise me"; onClicked: root.think(Palette.idea(Math.random)) }
        PillButton { visible: root.moody; icon: "tune"; text: "Mood"; primary: root.tuning; onClicked: root.tuning = !root.tuning }
        PillButton { visible: root.looks; icon: "add_photo_alternate"; text: "From a photo"; busy: picker.running || reader.running; onClicked: { root.problem = ""; picker.running = true } }
        Item { Layout.fillWidth: true }
        Label { visible: root.thinks || root.looks; text: "Dark"; color: Theme.subtext }
        Switch { id: dark; visible: root.thinks || root.looks; property bool chosen: root.from?.dark !== false; on: chosen; onToggled: { chosen = !chosen; if (root.idea) root.think(root.idea) } }
    }
    readonly property bool moody: Extras.on("moods")
    property bool tuning: false
    property var calm: null          // the colours from before the sliders were touched
    readonly property var still: ({ warm: 0, lively: 0, light: 0, strong: 0 })
    property var mood: still
    function feel(k, v) { if (!calm) calm = t; mood = Object.assign({}, mood, { [k]: Math.abs(v) < 0.06 ? 0 : v }); t = Rules.finish(Object.assign({}, calm, Palette.mood(calm, mood))) }
    function settle() { calm = null; mood = still }       // another colour or another idea: the sliders start from there
    GridLayout {
        visible: root.moody && root.tuning; Layout.fillWidth: true; columns: 2; columnSpacing: 22; rowSpacing: 6
        Repeater {
            model: [["warm", "Cold", "Warm"], ["lively", "Calm", "Lively"], ["light", "Deep", "Light"], ["strong", "Soft", "Strong"]]
            RowLayout {
                id: m
                required property var modelData
                readonly property real now: root.mood[modelData[0]]
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 10
                Label { text: m.modelData[1]; color: m.now < 0 ? Theme.text : Theme.subtext; font.pixelSize: Theme.px(12); Layout.preferredWidth: Theme.px(38); horizontalAlignment: Text.AlignRight }
                Item {
                    Layout.fillWidth: true; implicitHeight: 28
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: Theme.r(3); color: Theme.alpha(Theme.text, 0.12) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width / 2 + Math.min(0, m.now) * (parent.width / 2 - 9); width: Math.abs(m.now) * (parent.width / 2 - 9); height: 6; color: Theme.accent }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width / 2 - 1; width: 2; height: 12; color: Theme.alpha(Theme.text, 0.3) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: (parent.width - 18) * (m.now + 1) / 2; width: 18; height: 18; radius: Theme.r(9); color: Theme.accent; border.width: 3; border.color: Theme.bg }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true; function at(x) { return Math.max(-1, Math.min(1, (x - 9) / (width - 18) * 2 - 1)) } onPressed: e => root.feel(m.modelData[0], at(e.x)); onPositionChanged: e => root.feel(m.modelData[0], at(e.x)); onDoubleClicked: root.feel(m.modelData[0], 0) }
                }
                Label { text: m.modelData[2]; color: m.now > 0 ? Theme.text : Theme.subtext; font.pixelSize: Theme.px(12); Layout.preferredWidth: Theme.px(38) }
            }
        }
    }
    property var idea: null          // dark or not → a theme, so that can be changed after
    function think(f) { idea = f; settle(); t = Rules.finish(f(dark.on)) }
    Process {
        id: picker
        command: ["zenity", "--file-selection", "--title=A photo to take colours from", "--file-filter=Pictures | *.jpg *.jpeg *.png *.webp *.JPG *.JPEG *.PNG"]
        stdout: StdioCollector { id: picked }
        onExited: code => { const p = picked.text.replace(/\n$/, ""); if (code === 0 && p.startsWith("/")) { reader.file = p; reader.running = true } }
    }
    // only what lumen-do calls a picture is opened, as the kind it really is, from stdin: so neither the name nor what's in it can pick what ImageMagick does
    Process {
        id: reader
        property string file
        command: ["sh", "-c", 'timeout 5 "$HOME/.local/bin/lumen-do" picture "$1" || exit 3; case $(file -bL --mime-type -- "$1") in image/jpeg) k=jpeg;; image/png) k=png;; image/webp) k=webp;; *) exit 3;; esac; timeout 15 magick -limit memory 512MiB -limit disk 512MiB "$k:-[0]" -alpha off -resize 160x160 -depth 8 -colors 28 -format %c histogram:info:- < "$1"', "sh", file]
        stdout: StdioCollector { id: colours }
        onExited: code => {
            const l = Palette.histogram(colours.text);
            if (code !== 0 || !l.length) { root.problem = "That picture can't be read"; return }
            root.think(dark => Palette.photo(l, dark));
        }
    }

    RowLayout {
        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14
        GridLayout {
            columns: 2; columnSpacing: 8; rowSpacing: 8
            Layout.preferredWidth: 360; Layout.fillWidth: false; Layout.alignment: Qt.AlignTop
            Repeater {
                model: Rules.PICKED
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool sel: root.key === modelData[0]
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    implicitHeight: 54; radius: Theme.r(16)
                    color: hov.hovered ? Theme.surface2 : Theme.surface
                    border.width: sel ? 2 : 1; border.color: sel ? Theme.accent : Theme.alpha(Theme.text, 0.1)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                        spacing: 10
                        Rectangle { implicitWidth: 28; implicitHeight: 28; radius: Theme.r(14); color: root.t[row.modelData[0]]; border.width: 1; border.color: Theme.alpha(Theme.text, 0.2) }
                        ColumnLayout {
                            spacing: 0; Layout.fillWidth: true
                            Label { text: row.modelData[1]; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Label { text: root.t[row.modelData[0]]; color: Theme.subtext; font.pixelSize: Theme.px(11); font.family: Theme.mono }
                        }
                    }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.key = row.modelData[0] }
                }
            }
        }
        ColourPicker {
            Layout.fillWidth: true; Layout.fillHeight: true
            value: root.t[root.key]
            onPicked: v => { root.settle(); root.t = Rules.change(root.t, root.key, v) }
        }
    }
    Label {
        text: root.problem || root.warning || "The shades in between follow the background and text."
        color: root.problem ? Theme.red : root.warning ? Theme.yellow : Theme.subtext
        font.pixelSize: Theme.px(12); Layout.fillWidth: true
    }
}
