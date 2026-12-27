import QtQuick
import QtQuick.Effects

// A file or a folder in Flow. A folder holds a little fan of what's in it, and opens up when you come near.
Item {
    id: card
    required property var flow
    required property var room
    required property string modelData
    readonly property string name: modelData
    readonly property var d: (room.rev, room.info[modelData] ?? { name: modelData, kind: "o", mt: 0, size: 0, key: "" })
    readonly property bool folder: d.kind === "d"
    readonly property string path: room.where[name]?.[0] ?? flow.join(room.path, name)
    readonly property color hue: folder ? flow.hue(path) : room.hue
    readonly property bool lines: flow.zoom === 0
    readonly property bool sel: flow.picked[name] === true
    readonly property bool over: ma.containsMouse && !flow.carried.length
    readonly property bool taken: flow.pocket.length > 0 && flow.pocket.some(p => p.path === path && !p.copy)
    property string thumb: ""
    property string words: ""
    property var peek: null

    function load() {
        if (folder) { if (flow.bin) return; peek = flow.peeks[path] ?? peek; if (!flow.peeks[path] && !lines) flow.send({ q: "peek", dir: path }) }
        else if ("ivpajz".indexOf(d.kind) >= 0) { thumb = flow.thumbs[path] ?? ""; flow.ask(path, d.kind, d.mt) }
        else if (d.kind === "t" && !lines) { if (flow.texts[path] === undefined) flow.send({ q: "text", path: path }); else words = flow.texts[path] }
    }
    Component.onCompleted: load()
    onLinesChanged: load()
    property int was: d.mt
    onDChanged: if (d.mt !== was) { was = d.mt; delete flow.thumbs[path]; delete flow.texts[path]; load() } else if (folder && !flow.peeks[path]) load()
    Connections {
        target: card.flow
        function onGotThumb(p) { if (p === card.path) card.thumb = card.flow.thumbs[p] }
        function onGotText(p) { if (p === card.path) card.words = card.flow.texts[p] }
        function onGotPeek(p) { if (p === card.path) card.peek = card.flow.peeks[p] }
    }

    Rectangle {
        anchors { fill: parent; margins: card.lines ? 2 : 4 }
        radius: card.lines ? 14 : 20
        color: dropHere.containsDrag ? Look.alpha(card.hue, 0.45) : card.sel ? Look.alpha(Look.accent, 0.24) : card.over ? Look.alpha(Look.text, 0.06) : "transparent"
        border.width: card.sel || card.flow.cursor === card.name ? 2 : 0; border.color: card.sel ? Look.accent : Look.alpha(Look.accent, 0.5)
    }

    Item {
        id: face
        visible: !card.lines; opacity: card.taken ? 0.35 : 1
        x: 10; y: 10; width: parent.width - 20; height: width / 1.6

        // a folder
        Item {
            anchors.fill: parent; visible: card.folder
            readonly property var pics: card.peek?.pics ?? []
            readonly property int sheets: Math.min(3, card.peek?.n ?? 0)
            id: fan
            Rectangle { x: 0; y: parent.height * 0.13; width: parent.width; height: parent.height * 0.87; radius: parent.width * 0.075; color: Look.mix(Look.surface, card.hue, 0.3); antialiasing: true }
            Rectangle { x: 0; y: parent.height * 0.04; width: parent.width * 0.38; height: parent.height * 0.3; radius: parent.width * 0.06; color: Look.mix(Look.surface, card.hue, 0.3); antialiasing: true }
            Repeater {
                model: card.folder && !card.lines ? fan.sheets : 0
                Rectangle {
                    required property int index
                    readonly property string pic: fan.pics[index] ?? ""
                    readonly property real side: fan.sheets === 1 ? 0 : index - (fan.sheets - 1) / 2
                    readonly property bool wide: card.over || dropHere.containsDrag
                    width: fan.width * 0.52; height: width / 1.6; radius: width * 0.055; antialiasing: true
                    color: pic ? "transparent" : Look.mix(Look.surface, Look.text, 0.62 - index * 0.13)
                    x: (fan.width - width) / 2 + side * fan.width * (wide ? 0.27 : 0.2); y: fan.height * (wide ? 0.0 : 0.13) + Math.abs(side) * fan.height * 0.05
                    rotation: side * (wide ? 13 : 7); z: 2 - Math.abs(side)
                    Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    Image { anchors.fill: parent; source: parent.pic ? "file://" + parent.pic : ""; sourceSize.width: 320; asynchronous: true; mipmap: true; antialiasing: true }
                }
            }
            Rectangle {   // the front
                z: 3
                x: 0; width: parent.width; anchors.bottom: parent.bottom; height: parent.height * (card.over || dropHere.containsDrag ? 0.46 : 0.56); radius: parent.width * 0.075; antialiasing: true
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                color: Look.mix(Look.surface, card.hue, 0.52)
                Text { visible: (card.peek?.n ?? 0) > 0; anchors { right: parent.right; bottom: parent.bottom; margins: parent.width * 0.055 } text: card.peek?.n ?? ""; color: Look.alpha(Look.dark ? "#ffffff" : "#000000", 0.62); font { family: Look.font; pixelSize: Math.max(11, fan.width * 0.075); weight: Font.Bold } }
            }
        }

        // a file
        Rectangle {
            anchors.fill: parent; visible: !card.folder && (!pic.shown || card.d.kind === "j" || card.d.kind === "z"); radius: width * 0.06; antialiasing: true; clip: true
            color: Look.mix(Look.surface, card.hue, 0.15)
            Text {
                visible: card.words !== ""; anchors { fill: parent; margins: parent.width * 0.06 } clip: true
                text: card.words.slice(0, 700); textFormat: Text.PlainText; color: Look.alpha(Look.text, 0.75); lineHeight: 1.2; font { family: Look.mono; pixelSize: Math.max(6, parent.width * 0.038) }
            }
            Text {   // no picture: what it is, large
                visible: !pic.shown && card.words === ""; anchors.centerIn: parent
                readonly property string ext: { const i = card.name.lastIndexOf("."); return i > 0 && card.name.length - i < 9 ? card.name.slice(i + 1) : "" }
                text: ext || "file"; textFormat: Text.PlainText; color: Look.mix(Look.surface, card.hue, ext ? 0.7 : 0.4); font { family: Look.font; pixelSize: parent.width * Math.min(0.24, 0.9 / Math.max(3, text.length)); weight: Font.Black }
            }
        }
        Image {
            id: pic
            readonly property bool shown: status === Image.Ready
            anchors.fill: parent; source: card.thumb && !card.lines ? "file://" + card.thumb : ""; sourceSize.width: 420; asynchronous: true; mipmap: true
            Icon { visible: card.d.kind === "v" && pic.shown; anchors.centerIn: parent; name: "play_arrow"; filled: true; size: Math.max(24, pic.width * 0.2); color: "white"; opacity: 0.92 }
        }
    }

    // its name
    Text {
        visible: !card.lines && card.flow.renaming !== card.name
        anchors { left: parent.left; right: parent.right; top: face.bottom; leftMargin: 10; rightMargin: 10; topMargin: 6 }
        text: card.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignHCenter; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold }
    }
    Text {
        visible: !card.lines && card.flow.zoom > 1 && card.flow.renaming !== card.name
        anchors { left: parent.left; right: parent.right; top: face.bottom; leftMargin: 10; rightMargin: 10; topMargin: 24 }
        text: card.flow.bin ? "from " + card.flow.base(card.flow.parentOf(card.room.where[card.name]?.[1] || "/?")) : card.folder ? card.flow.when(card.d.mt) : card.flow.size(card.d.size) + (card.flow.sort === "new" ? "   " + card.flow.when(card.d.mt) : "")
        textFormat: Text.PlainText; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; color: Look.subtext; font { family: Look.font; pixelSize: 11 }
    }

    // or all of it on one line
    Item {
        visible: card.lines; anchors { fill: parent; leftMargin: 14; rightMargin: 16 } opacity: card.taken ? 0.35 : 1
        Icon { id: li; anchors.verticalCenter: parent.verticalCenter; name: card.flow.icon(card.d.kind); size: 20; filled: card.folder; color: Look.mix(Look.surface, card.hue, 0.85) }
        Text { visible: card.flow.renaming !== card.name; anchors { left: li.right; leftMargin: 12; right: lt.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: card.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; color: Look.text; font { family: Look.font; pixelSize: 13; weight: Font.Medium } }
        Text { id: lt; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: card.folder || card.flow.sort === "new" ? card.flow.when(card.d.mt) : card.flow.size(card.d.size); color: Look.subtext; font { family: Look.font; pixelSize: 12 } }
    }

    MouseArea {
        id: ma
        anchors { fill: parent; margins: card.lines ? 2 : 4 }
        hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; enabled: card.flow.renaming !== card.name
        property real sx; property real sy; property bool moved: false
        onPressed: e => {
            card.flow.renaming = ""; card.flow.forceActiveFocus(); sx = e.x; sy = e.y; moved = false;
            if (e.button === Qt.RightButton) { if (!card.sel) card.flow.choose(card.name); else card.flow.cursor = card.name; card.flow.spin(ma, e.x, e.y) }
        }
        onPositionChanged: e => {
            if (pressedButtons & Qt.RightButton) { const p = mapToItem(card.flow, e.x, e.y); card.flow.ring.aim(p.x, p.y) }
            else if (pressedButtons & Qt.LeftButton && !moved && Math.hypot(e.x - sx, e.y - sy) > 10) { moved = true; card.flow.carry(card, card.name) }
        }
        onReleased: e => { if (e.button === Qt.RightButton) card.flow.ring.let_() }
        onClicked: e => {
            if (e.button !== Qt.LeftButton || moved) return;
            if (e.modifiers & Qt.ControlModifier) card.flow.toggle(card.name);
            else if (e.modifiers & Qt.ShiftModifier) card.flow.stretch(card.name);
            else if (card.folder && !card.flow.bin) card.flow.open(card.name, face.visible ? face : card);
            else card.flow.choose(card.name);
        }
        onDoubleClicked: e => { if (e.button === Qt.LeftButton && !card.folder && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) card.flow.open(card.name, card) }
    }
    DropArea {
        id: dropHere
        anchors.fill: parent; enabled: card.folder && !card.flow.bin && !card.sel
        onDropped: e => card.flow.dropped(e, card.path)
        Timer { interval: 900; running: dropHere.containsDrag; onTriggered: card.flow.go(card.path, card) }
    }

    Loader {
        active: card.flow.renaming === card.name && card.flow.dir === card.room.path
        anchors { left: parent.left; right: parent.right; leftMargin: card.lines ? 40 : 6; rightMargin: 6 }
        y: card.lines ? 5 : face.y + face.height + 3
        sourceComponent: Rectangle {
            height: 32; radius: 16; color: Look.bg; border.width: 2; border.color: Look.accent
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: TextInput.AlignVCenter; clip: true
                text: card.name; color: Look.text; selectionColor: Look.accent; selectedTextColor: Look.accentFg; font { family: Look.font; pixelSize: 13; weight: Font.DemiBold }
                Component.onCompleted: { forceActiveFocus(); const i = card.folder ? -1 : text.lastIndexOf("."); select(0, i > 0 ? i : text.length) }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) card.flow.rename(card.name, text);
                    else if (e.key === Qt.Key_Escape) { card.flow.renaming = ""; card.flow.forceActiveFocus() }
                    else if (e.key === Qt.Key_Tab) {} else return;
                    e.accepted = true;
                }
            }
        }
    }
}
