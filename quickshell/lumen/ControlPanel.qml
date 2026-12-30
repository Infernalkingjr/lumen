import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "ZenRules.js" as ZenRules

// Quick settings, music and notifications. Lives inside the island.
Item {
        id: ov
        property bool queued: false      // what's next is open
        readonly property bool hums: UpNext.on && player === Play.hum
        implicitWidth: Math.round(360 * Math.max(1, Prefs.textSize))
        implicitHeight: (page === "" ? col.implicitHeight : sub.item?.implicitHeight ?? 100) + 32
        property string page: ""          // wifi | bluetooth | sound, or the start
        // loaded only when opened: on a Quickshell without them, the rest still works
        Loader {
            id: sub
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
            source: ({ wifi: "WifiPage.qml", bluetooth: "BluetoothPage.qml", sound: "SoundPage.qml" })[ov.page] ?? ""
            Connections { target: sub.item; function onBack() { ov.page = "" } }
            transform: Translate { id: turn }
        }
        // Smooth: a page comes in from the side its arrow points to, and the start comes back from the other
        onPageChanged: if (Motion.on) { turn.x = page ? 40 : 0; back.x = page ? 0 : -40; (page ? sub : col).opacity = 0; turning.restart() }
        ParallelAnimation {
            id: turning
            NumberAnimation { target: turn; property: "x"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint }
            NumberAnimation { target: back; property: "x"; to: 0; duration: Motion.move; easing.type: Easing.OutQuint }
            NumberAnimation { targets: [sub, col]; property: "opacity"; to: 1; duration: Motion.quick }
        }
        Component.onCompleted: { page = Lumen.controlPage; Lumen.controlPage = ""; Sys.readBrightness(); Sys.readNet() }

        readonly property var player: Play.player

        ColumnLayout {
            id: col
            visible: ov.page === ""
            transform: Translate { id: back }
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
            spacing: 10
            GlideAll { row: col; down: true; pops: false }

            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 0; Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: Qt.formatDateTime(new Date(), "dddd"); font.pixelSize: Theme.px(16); font.weight: Font.Bold }
                    Label { Layout.fillWidth: true; text: Qt.formatDateTime(new Date(), "d MMMM yyyy") + "  ·  " + Theme.name; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                }
                IconButton { icon: "settings"; onClicked: if (Prefs.original) Lumen.openStudio("settings"); else Lumen.openSettings("") }
                IconButton { icon: "palette"; onClicked: Lumen.openStudio("themes") }
                IconButton { icon: "lock"; onClicked: Lumen.lock() }
                IconButton { icon: "power_settings_new"; iconColor: Theme.red; onClicked: Lumen.toggle("power") }
            }

            RowLayout {
                visible: Updates.available
                Layout.fillWidth: true; Layout.leftMargin: 6
                spacing: 8
                Icon { name: "download"; size: 17; color: Theme.accent }
                Label { text: Updates.local ? "Lumen has changes" : "Lumen " + Updates.latest + " is out"; Layout.fillWidth: true }
                PillButton { text: "See what's new"; onClicked: { Lumen.settingsGroup = "system"; Lumen.studioTab = "settings"; Lumen.panel = "studio" } }
            }

            Flow {
                Layout.fillWidth: true
                visible: SystemTray.items.values.length > 0
                spacing: 2
                Repeater {
                    model: SystemTray.items
                    TrayItem { required property var modelData; item: modelData }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2; columnSpacing: 8; rowSpacing: 8
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    icon: Sys.netIcon; title: "Wi-Fi"; on: Sys.wifiOn
                    subtitle: !Sys.wifiOn ? "Off" : Sys.ssid || "Not connected"
                    more: true; onOpened: ov.page = "wifi"
                    onClicked: Sys.setWifi(!Sys.wifiOn)
                }
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    icon: "bluetooth"; title: "Bluetooth"; on: Sys.btOn
                    subtitle: Sys.btOn ? "On" : "Off"
                    more: true; onOpened: ov.page = "bluetooth"
                    onClicked: Sys.setBt(!Sys.btOn)
                }
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.columnSpan: saver.visible ? 1 : 2
                    icon: "sports_esports"; title: "Game mode"; on: Game.on
                    subtitle: !Game.on ? "Off" : Notifs.held.length ? Notifs.held.length + (Notifs.held.length > 1 ? " notifications" : " notification") + " waiting" : saver.visible ? "On" : "Blur, animations and widgets are off"
                    onClicked: Game.toggle()
                }
                Tile {
                    id: saver
                    visible: Sys.hasBattery && (!Prefs.original || LowPower.on)
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    icon: "energy_savings_leaf"; title: "Low power"; on: LowPower.on
                    subtitle: !LowPower.on ? "Off" : LowPower.byItself ? "Until you plug in" : "On"
                    onClicked: LowPower.toggle()
                }
                Tile {
                    visible: Zen.prefs.bar || Zen.on
                    Layout.fillWidth: true; Layout.columnSpan: 2
                    tinted: true; tint: ZenRules.GREEN; ink: ZenRules.INK
                    icon: "spa"; title: Zen.name; on: Zen.on
                    subtitle: Zen.on ? "On. Click to leave" : "Calm music, no distractions"
                    more: true; onOpened: if (Zen.on) Lumen.panel = "zen"; else Lumen.openSettings("zen")
                    onClicked: Zen.toggle()
                }
            }

            // the smaller toggles: one row of round buttons with a caption
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: [
                        { icon: Lumen.dnd ? "notifications_off" : "notifications", label: "Silence", on: Lumen.dnd, act: () => Lumen.dnd = !Lumen.dnd },
                        { icon: "nightlight", label: "Night", on: Sys.nightLight, act: () => Sys.setNightLight(!Sys.nightLight) },
                        { icon: "coffee", label: "Awake", on: Sys.caffeine, act: () => Sys.setCaffeine(!Sys.caffeine) },
                        { icon: Sys.recording ? "stop_circle" : "screen_record", label: Sys.recording ? Sys.recTime : "Record", on: Sys.recording,
                          act: () => { if (!Sys.recording) Lumen.close(); Sys.toggleRecording() } },
                        { icon: "screenshot_region", label: "Capture", on: false,
                          act: () => { Lumen.close(); Quickshell.execDetached(["sh", "-c", "sleep 0.4; " + Lumen.home + "/.local/bin/lumen-do screenshot area"]) } },
                        { icon: "shuffle", label: "Shuffle", on: false, act: () => Lumen.lumen(["wall", "random"]) }
                    ]
                    delegate: Item {
                        id: tog
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        implicitHeight: togCol.implicitHeight
                      ColumnLayout {
                        id: togCol
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: 42; implicitHeight: 42; radius: Theme.r(21)
                            color: modelData.on ? Theme.accent : rb.containsMouse ? Theme.alpha(Theme.text, 0.14) : Theme.alpha(Theme.text, 0.08)
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                            scale: rb.pressed ? 0.92 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.ms(120) } }
                            Icon { anchors.centerIn: parent; name: modelData.icon; size: 20; filled: modelData.on; color: modelData.on ? Theme.accentFg : Theme.text }
                            MouseArea { id: rb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label; font.pixelSize: Theme.px(10); color: Theme.subtext
                            font.features: { "tnum": 1 }
                        }
                      }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Slider {
                    Layout.fillWidth: true
                    value: Sys.volume; icon: Sys.volumeIcon
                    onMoved: v => Sys.setVolume(v)
                    onIconClicked: Sys.toggleMute()
                }
                IconButton { visible: !Prefs.original; icon: "tune"; onClicked: ov.page = "sound" }
            }
            Slider {
                Layout.fillWidth: true
                visible: Sys.hasMic
                value: Sys.micMuted ? 0 : Sys.micVolume; icon: Sys.micIcon
                onMoved: v => Sys.setMicVolume(v)
                onIconClicked: Sys.toggleMicMute()
            }
            RowLayout {
                visible: Sys.hasMic && Sys.micApps !== ""
                Layout.leftMargin: 6; spacing: 6
                Icon { name: "mic"; size: 14; filled: true; color: Theme.yellow }
                Label {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: (Sys.micMuted ? "Muted, but " : "") + Sys.micApps + (Sys.micApps.includes(",") ? " are" : " is") + " using the microphone"
                    font.pixelSize: Theme.px(11); color: Theme.subtext
                }
            }
            Slider {
                Layout.fillWidth: true
                visible: Sys.hasBrightness
                value: Sys.brightness; icon: "light_mode"
                onMoved: v => Sys.setBrightness(v)
            }

            // music
            Rectangle {
                Layout.fillWidth: true
                visible: Prefs.original && ov.player !== null && (ov.player.trackTitle ?? "") !== ""
                implicitHeight: 62
                radius: Theme.r(Theme.radiusSmall + 4)
                color: Theme.alpha(Theme.text, 0.06)
                clip: true
                Image {
                    anchors.fill: parent
                    source: ov.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 720
                    opacity: 0.18
                }
                RowLayout {
                    anchors { fill: parent; margins: 10 }
                    spacing: ov.hums ? 3 : 12
                    ClippingRectangle {
                        Layout.rightMargin: ov.hums ? 7 : 0
                        implicitWidth: 44; implicitHeight: 44; radius: Theme.r(9); color: Theme.alpha(Theme.accent, 0.2)
                        Image { anchors.fill: parent; source: ov.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 176 }
                        Icon { anchors.centerIn: parent; name: "music_note"; visible: !(ov.player?.trackArtUrl); color: Theme.accent }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Label { text: ov.player?.trackTitle || "Nothing playing"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Label { text: ov.player?.trackArtist ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true }
                    }
                    // extras, for hum's song
                    IconButton { visible: Extras.on("heart") && ov.hums && UpNext.can; implicitWidth: 28; icon: "favorite"; filled: UpNext.liked; iconColor: UpNext.liked ? Theme.accent : Theme.text; onClicked: UpNext.heart() }
                    IconButton { visible: Extras.on("upnext") && ov.hums; implicitWidth: 28; icon: "queue_music"; active: ov.queued; onClicked: ov.queued = !ov.queued }
                    IconButton { icon: "skip_previous"; onClicked: ov.player.previous() }
                    IconButton { icon: ov.player?.isPlaying ? "pause" : "play_arrow"; active: true; onClicked: ov.player.togglePlaying() }
                    IconButton { icon: "skip_next"; onClicked: ov.player.next() }
                }
            }
            Loader { active: ov.queued && ov.hums && Prefs.original && Extras.on("upnext"); visible: active; Layout.fillWidth: true; sourceComponent: Component { UpNextList {} } }
            MusicCard { Layout.fillWidth: true; player: ov.player; visible: !Prefs.original && ov.player !== null && (ov.player.trackTitle ?? "") !== "" }

            // notifications
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Notifications"; font.weight: Font.DemiBold; Layout.fillWidth: true }
                Label {
                    text: "Clear all"; color: Theme.accent; font.pixelSize: Theme.px(12)
                    visible: Notifs.history.length > 0
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.clearAll() }
                }
            }
            Label {
                visible: Notifs.history.length === 0
                text: "You're all caught up"; color: Theme.muted; font.pixelSize: Theme.px(12)
                Layout.alignment: Qt.AlignHCenter; Layout.bottomMargin: 6
            }
            // grouped by app, newest app first; each group is a stack
            SmoothList {
                id: notifList
                key: "app"
                Layout.fillWidth: true
                visible: Notifs.history.length > 0
                implicitHeight: Math.min(contentHeight, 260)
                clip: true; spacing: 10
                property var open: ({})
                rows: {
                    const groups = [], byApp = {};
                    for (const n of Notifs.history.slice().reverse()) {
                        const app = n.appName || "Other";
                        if (!(app in byApp)) { byApp[app] = { app: app, items: [] }; groups.push(byApp[app]) }
                        byApp[app].items.push(n);
                    }
                    return groups;
                }
                delegate: NotifGroup {
                    required property var modelData
                    width: ListView.view.width
                    app: modelData.app
                    items: modelData.items
                    expanded: notifList.open[modelData.app] === true
                    onToggled: {
                        const o = Object.assign({}, notifList.open);
                        o[modelData.app] = !o[modelData.app];
                        notifList.open = o;
                    }
                }
            }
        }
    }
