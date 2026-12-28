import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// A small app store: search the Arch repos and Flathub, install or remove.
// Installs open a terminal so you can see what happens (and type your password for sudo).
ColumnLayout {
    id: root
    spacing: 10

    property string source: "arch"   // arch | aur | flathub
    property string query: ""
    property var results: []
    property bool loading: false
    property var installedFlatpaks: []

    readonly property var sources: [
        { id: "arch", label: "Arch", icon: "deployed_code" },
        { id: "flathub", label: "Flathub", icon: "package_2" }
    ]
    Component.onCompleted: Updates.askMore()
    readonly property var picks: Updates.extras.map(x => ({ source: "lumen", id: x.id, name: x.name, desc: x.about, installed: x.here })).concat(popular)
    readonly property var popular: [
        { source: "flathub", id: "org.prismlauncher.PrismLauncher", name: "Prism Launcher", desc: "Minecraft" },
        { source: "flathub", id: "dev.vencord.Vesktop", name: "Vesktop", desc: "Discord, with Vencord" },
        { source: "arch", id: "firefox", name: "Firefox", desc: "Web browser" },
        { source: "arch", id: "obs-studio", name: "OBS Studio", desc: "Record and stream your screen" },
        { source: "arch", id: "mpv", name: "mpv", desc: "Video player" },
        { source: "arch", id: "gimp", name: "GIMP", desc: "Image editor" },
        { source: "flathub", id: "md.obsidian.Obsidian", name: "Obsidian", desc: "Notes" },
        { source: "arch", id: "kitty", name: "kitty", desc: "Fast GPU terminal" },
        { source: "arch", id: "btop", name: "btop", desc: "Pretty system monitor" }
    ]

    function search() {
        const q = query.trim();
        if (q === "") { results = []; return; }
        loading = true;
        results = [];
        searchProc.command = source === "flathub"
            ? ["flatpak", "search", "--columns=application,name,description,version,remotes", q]
            : source === "aur" ? ["yay", "-Ssa", "--color", "never", "--topdown", q]
            : ["pacman", "-Ss", "--color", "never", q];
        searchProc.running = true;
    }

    function parse(text) {
        const out = [];
        if (source === "flathub") {
            for (const line of text.split("\n")) {
                const c = line.split("\t");
                if (c.length < 2 || !c[0].includes(".")) continue;
                out.push({ source: "flathub", id: c[0], name: c[1], desc: c[2] ?? "", version: c[3] ?? "",
                           installed: installedFlatpaks.includes(c[0]) });
            }
        } else {
            const lines = text.split("\n");
            for (let i = 0; i < lines.length; i++) {
                const m = lines[i].match(/^(\S+)\/(\S+) (\S+)(.*)$/);
                if (!m) continue;
                const desc = (lines[i + 1] ?? "").startsWith("    ") ? lines[i + 1].trim() : "";
                out.push({ source: source, repo: m[1], id: m[2], name: m[2], version: m[3], desc: desc,
                           installed: /\[installed|\(installed/i.test(m[4]) });
            }
        }
        return out.slice(0, 80);
    }

    function cmdFor(p, remove) {
        if (p.source === "lumen")
            return "\"$HOME/.local/bin/lumen-more\" " + (remove ? "remove " : "install ") + p.id;
        if (p.source === "flathub")
            return remove ? "flatpak uninstall --user " + p.id : "flatpak install --user flathub " + p.id;
        if (p.source === "aur")
            return remove ? "yay -Rns " + p.id : "yay -S " + p.id;
        return remove ? "sudo pacman -Rns " + p.id : "sudo pacman -S --needed " + p.id;
    }

    function run(p, remove) {
        termProc.command = ["foot", "-T", (remove ? "Removing " : "Installing ") + p.name, "-e", "sh", "-c",
            "echo; echo \"  $1\"; echo; " + cmdFor(p, remove) + "; echo; printf '  Done. Press Enter to close. '; read _",
            "lumen", (remove ? "Removing " : "Installing ") + p.name];
        termProc.running = true;
    }

    Process {
        id: searchProc
        stdout: StdioCollector { onStreamFinished: { root.results = root.parse(text); root.loading = false } }
        onExited: code => { if (code !== 0 && root.results.length === 0) root.loading = false }
    }
    Process {
        id: flatpakList
        running: true
        command: ["flatpak", "list", "--app", "--columns=application"]
        stdout: StdioCollector { onStreamFinished: root.installedFlatpaks = text.trim().split("\n") }
    }
    Process {
        id: termProc
        onExited: { flatpakList.running = true; Updates.askMore(); if (root.query) root.search() }
    }

    // ---------- header ----------
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        ColumnLayout {
            spacing: 2
            Label { text: "Apps"; font.pixelSize: Theme.px(17); font.weight: Font.Bold }
            Label { text: "Installing opens a terminal. Arch apps ask for your password."; color: Theme.subtext; font.pixelSize: Theme.px(12) }
        }
        Item { Layout.fillWidth: true }
        Row {
            spacing: 4
            Repeater {
                model: root.sources
                Rectangle {
                    id: src
                    required property var modelData
                    readonly property bool sel: root.source === modelData.id
                    width: srow.implicitWidth + 22; height: 32; radius: Theme.r(16)
                    color: sel ? Theme.accent : sm.containsMouse ? Theme.alpha(Theme.text, 0.12) : Theme.alpha(Theme.text, 0.06)
                    Behavior on color { ColorAnimation { duration: Theme.anim } }
                    RowLayout {
                        id: srow; anchors.centerIn: parent; spacing: 5
                        Icon { name: src.modelData.icon; size: 16; color: src.sel ? Theme.accentFg : Theme.text }
                        Label { text: src.modelData.label; font.pixelSize: Theme.px(12); color: src.sel ? Theme.accentFg : Theme.text }
                    }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.source = src.modelData.id; root.search() } }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40; radius: Theme.r(20)
        color: Theme.alpha(Theme.text, 0.07)
        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            spacing: 10
            Icon { name: root.loading ? "progress_activity" : "search"; size: 19; color: Theme.accent
                   RotationAnimation on rotation { running: root.loading; from: 0; to: 360; loops: Animation.Infinite; duration: 900 } }
            TextInput {
                id: field
                Layout.fillWidth: true
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(14)
                clip: true; selectionColor: Theme.accent
                Component.onCompleted: forceActiveFocus()
                onAccepted: { root.query = text; root.search() }
                Text { visible: !field.text; text: "Search for an app and press Enter"; color: Theme.muted; font: field.font; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // ---------- results (or popular picks) ----------
    Label {
        visible: root.query === ""
        text: "Popular picks"; font.weight: Font.DemiBold; color: Theme.subtext; font.pixelSize: Theme.px(12)
    }
    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: root.query === "" ? root.picks : root.results
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property bool installed: modelData.installed === true
            width: ListView.view.width
            height: 58
            radius: Theme.r(14)
            color: rm.containsMouse ? Theme.alpha(Theme.text, 0.07) : Theme.alpha(Theme.text, 0.035)
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true }
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                spacing: 12
                Rectangle {
                    implicitWidth: 36; implicitHeight: 36; radius: Theme.r(11)
                    color: Theme.alpha(row.modelData.source === "flathub" ? Theme.blue : row.modelData.source === "aur" ? Theme.yellow : Theme.accent, 0.2)
                    Label {
                        anchors.centerIn: parent
                        text: (row.modelData.name ?? "?").charAt(0).toUpperCase()
                        font.pixelSize: Theme.px(16); font.weight: Font.Bold
                        color: row.modelData.source === "flathub" ? Theme.blue : row.modelData.source === "aur" ? Theme.yellow : Theme.accent
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    RowLayout {
                        spacing: 8
                        Label { text: row.modelData.name; font.weight: Font.DemiBold; font.pixelSize: Theme.px(14) }
                        Label { text: row.modelData.source === "lumen" ? "Comes with Lumen" : row.modelData.source === "flathub" ? "Flathub" : row.modelData.source === "aur" ? "AUR" : (row.modelData.repo ?? "Arch")
                                color: Theme.muted; font.pixelSize: Theme.px(11) }
                        Label { text: row.modelData.version ?? ""; color: Theme.muted; font.pixelSize: Theme.px(11); Layout.maximumWidth: 120 }
                    }
                    Label { text: row.modelData.desc ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                }
                PillButton {
                    visible: row.installed
                    text: "Remove"
                    onClicked: root.run(row.modelData, true)
                }
                PillButton {
                    text: row.installed ? "Installed" : "Get"
                    icon: row.installed ? "check" : "download"
                    primary: !row.installed
                    enabled: !row.installed
                    onClicked: root.run(row.modelData, false)
                }
            }
        }
        footer: Item {
            width: list.width; height: 40
            Label {
                anchors.centerIn: parent
                visible: root.query !== "" && !root.loading && root.results.length === 0
                text: "No apps found"; color: Theme.subtext
            }
        }
    }
}
