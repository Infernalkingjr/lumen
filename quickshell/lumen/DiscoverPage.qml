import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// Browse and download wallpapers from Wallhaven (safe-for-work only).
ColumnLayout {
    id: root
    spacing: 10

    property string query: ""
    property string sorting: "toplist"
    property string categories: "110"
    property int page: 1
    property var results: []
    property bool loading: false
    property string error: ""

    readonly property var chips: [
        { label: "Top", q: "", sort: "toplist" },
        { label: "Random", q: "", sort: "random" },
        { label: "Nature", q: "nature", sort: "relevance" },
        { label: "Space", q: "space", sort: "relevance" },
        { label: "Minimal", q: "minimalism", sort: "relevance" },
        { label: "City", q: "city night", sort: "relevance" },
        { label: "Abstract", q: "abstract", sort: "relevance" },
        { label: "Anime", q: "anime", sort: "relevance" }
    ]
    property string activeChip: "Top"

    function search(reset) {
        if (reset) { page = 1; results = []; }
        loading = true; error = "";
        const params = [
            "q=" + encodeURIComponent(query), "categories=" + categories, "purity=100",
            "sorting=" + sorting, "order=desc", "topRange=1M", "atleast=1920x1080",
            "ratios=16x9,16x10", "page=" + page
        ];
        const xhr = asking = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            loading = false;
            if (xhr.status !== 200) { error = "Couldn't reach Wallhaven (" + xhr.status + ")"; return; }
            try {
                const data = JSON.parse(xhr.responseText).data;
                results = results.concat(data.map(w => ({ id: w.id, url: w.path, thumb: w.thumbs.small, res: w.resolution })));
                if (results.length === 0) error = "Nothing found";
            } catch (e) { error = "Unexpected reply from Wallhaven"; }
        };
        xhr.open("GET", "https://wallhaven.cc/api/v1/search?" + params.join("&"));
        xhr.send();
    }
    property var asking: null        // closed before the answer: nobody is there to get it
    Component.onDestruction: if (asking) { asking.onreadystatechange = () => {}; asking.abort() }
    Component.onCompleted: search(true)

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        ColumnLayout {
            spacing: 2
            Label { text: "Discover"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
            Label { text: "Click a wallpaper to download it and use it. The arrow only downloads."; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            implicitWidth: 230; implicitHeight: 36; radius: Theme.r(18)
            color: Theme.alpha(Theme.text, 0.07)
            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                Icon { name: "search"; size: 18; color: Theme.subtext }
                TextInput {
                    id: field
                    Layout.fillWidth: true
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13)
                    clip: true
                    selectionColor: Theme.accent
                    onAccepted: { root.query = text; root.sorting = "relevance"; root.activeChip = ""; root.search(true) }
                    Text { visible: !field.text; text: "Search Wallhaven"; color: Theme.muted; font: field.font; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: root.chips
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool sel: root.activeChip === modelData.label
                implicitWidth: cl.implicitWidth + 24; implicitHeight: 30; radius: Theme.r(15)
                color: sel ? Theme.accent : cm.containsMouse ? Theme.alpha(Theme.text, 0.12) : Theme.alpha(Theme.text, 0.06)
                Behavior on color { ColorAnimation { duration: Theme.anim } }
                Label { id: cl; anchors.centerIn: parent; text: chip.modelData.label; font.pixelSize: Theme.px(12)
                        color: chip.sel ? Theme.accentFg : Theme.text }
                MouseArea {
                    id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.activeChip = chip.modelData.label; field.text = "";
                        root.query = chip.modelData.q; root.sorting = chip.modelData.sort;
                        root.categories = chip.modelData.label === "Anime" ? "010" : "110";
                        root.search(true);
                    }
                }
            }
        }
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / 3)
        cellHeight: Math.floor(cellWidth * 9 / 16) + 4
        model: root.results
        onAtYEndChanged: if (atYEnd && !root.loading && root.results.length > 0 && root.error === "") { root.page++; root.search(false) }

        delegate: Item {
            id: cell
            required property var modelData
            property string state_: ""   // "" | busy | done | failed
            width: grid.cellWidth; height: grid.cellHeight

            Process {
                id: dl
                property bool apply: true
                command: ["sh", "-c", 'p=$("$0" wall get "$1") || exit 1; [ "$2" = 1 ] && "$0" wall set "$p"; exit 0',
                          Lumen.bin, cell.modelData.url, apply ? "1" : "0"]
                onExited: code => { cell.state_ = code === 0 ? "done" : "failed"; Lumen.makeThumbs() }
            }
            function get(apply) {
                if (state_ === "busy") return;
                state_ = "busy"; dl.apply = apply; dl.running = true;
            }

            ClippingRectangle {
                anchors { fill: parent; margins: 5 }
                radius: Theme.r(14)
                color: Theme.surface2
                scale: ma.pressed ? 0.96 : ma.containsMouse ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
                Image {
                    anchors.fill: parent
                    source: cell.modelData.thumb
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(300) } }
                }
                MouseArea {
                    id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: cell.get(true)
                }
                Rectangle {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                    visible: ma.containsMouse
                    implicitWidth: rl.implicitWidth + 14; implicitHeight: 22; radius: Theme.r(11)
                    color: Qt.rgba(0, 0, 0, 0.6)
                    Label { id: rl; anchors.centerIn: parent; text: cell.modelData.res; color: "white"; font.pixelSize: Theme.px(11) }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    visible: ma.containsMouse || dlm.containsMouse || cell.state_ !== ""
                    width: 30; height: 30; radius: Theme.r(15)
                    color: cell.state_ === "done" ? Theme.green : cell.state_ === "failed" ? Theme.red : Qt.rgba(0, 0, 0, 0.6)
                    Icon {
                        anchors.centerIn: parent; size: 18
                        name: cell.state_ === "busy" ? "progress_activity" : cell.state_ === "done" ? "check"
                              : cell.state_ === "failed" ? "error" : "download"
                        color: cell.state_ === "done" || cell.state_ === "failed" ? Theme.accentFg : "white"
                        RotationAnimation on rotation { running: cell.state_ === "busy"; from: 0; to: 360; loops: Animation.Infinite; duration: 900 }
                    }
                    MouseArea { id: dlm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cell.get(false) }
                }
            }
        }
        footer: Item {
            width: grid.width; height: 50
            Label { anchors.centerIn: parent; text: root.loading ? "Loading…" : root.error; color: Theme.subtext }
        }
    }
}
