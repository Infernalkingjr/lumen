import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris

// The dynamic island: one pill at the top centre that morphs into whatever is needed.
//   compact  → workspaces · clock · status
//   hover    → + date + now playing + what connected apps are doing
//   osd      → volume / brightness slider for a moment
//   notif    → the newest notification
//   control / launcher / studio / power / overview → the island grows into that panel
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        // Super+Shift+Space hides the island; it still appears for panels and the battery warning
        visible: !Lumen.islandHidden || Lumen.panel !== "" || Notifs.important

        readonly property bool onFocused: Lumen.focusedScreen() === modelData
        readonly property string panel: onFocused ? Lumen.panel : ""
        readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
        readonly property bool playing: player?.isPlaying ?? false
        readonly property bool fullscreen: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false

        // ---------- what the island shows right now ----------
        property string osdKind: ""      // volume | brightness | ""
        readonly property var notif: onFocused ? (Notifs.popups[0] ?? null) : null
        readonly property string mode: panel !== "" ? panel
            : osdKind !== "" ? "osd"
            : notif !== null ? "notif"
            : hover.hovered ? "hover" : "compact"

        // ---------- a MacBook's camera notch ----------
        // Known by the exact size of the screen in pixels: [notch height, notch width with a little room].
        // When the system already keeps the notch strip black, the screen is shorter and nothing matches.
        readonly property var hyprMon: Hyprland.monitorFor(modelData)
        readonly property var notch: ({
            "3024x1964": [74, 410], "3456x2234": [74, 410], "2560x1664": [64, 366], "2880x1864": [64, 366]
        })[(hyprMon?.width ?? 0) + "x" + (hyprMon?.height ?? 0)] ?? null
        readonly property int notchH: notch ? Math.ceil(notch[0] / (hyprMon.scale || 1)) : 0
        readonly property int notchW: notch ? Math.ceil(notch[1] / (hyprMon.scale || 1)) : 0
        readonly property int bar: Math.max(36, notchH)   // height of the closed island
        // the closed island goes around the notch, everything else starts below it
        readonly property int inset: mode === "compact" || mode === "hover" ? 0 : notchH

        function showOsd(kind) { osdKind = kind; osdTimer.restart() }
        Timer { id: osdTimer; interval: 1600; onTriggered: win.osdKind = "" }
        Binding { target: Notifs; property: "paused"; value: hover.hovered }

        property bool armed: false   // don't flash the volume OSD at startup
        Timer { running: true; interval: 1500; onTriggered: win.armed = true }
        Connections {
            target: Sys
            function onVolumeChanged() { if (win.armed && win.onFocused) win.showOsd("volume") }
            function onMutedChanged() { if (win.armed && win.onFocused) win.showOsd("volume") }
        }
        Connections {
            target: Lumen
            function onOsdRequested(kind) { if (win.onFocused) win.showOsd(kind) }
        }

        // ---------- the layer surface ----------
        anchors { top: true; left: true; right: true }
        implicitHeight: modelData.height
        exclusiveZone: win.bar + 2
        color: "transparent"
        WlrLayershell.layer: Notifs.important ? WlrLayer.Overlay : WlrLayer.Top   // over a fullscreen game too
        WlrLayershell.namespace: "lumen-island"
        WlrLayershell.keyboardFocus: panel !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // clicks pass through everywhere except the island, unless a panel is open
        mask: Region { item: win.panel !== "" ? catcher : island }

        MouseArea {
            id: catcher
            anchors.fill: parent
            enabled: win.panel !== ""
            onClicked: Lumen.close()
        }
        // only there while a panel is: a Shortcut left over when Lumen quits is taken down after Qt's
        // list of shortcuts, and that crashes
        Loader { active: win.panel !== ""; sourceComponent: Component { Item { Shortcut { sequence: "Escape"; onActivated: Lumen.close() } } } }

        // ---------- the island ----------
        readonly property Item current: ({
            compact: compactView, hover: compactView, osd: osdView, notif: notifView,
            control: controlLoader, launcher: launcherLoader, studio: studioLoader, power: powerLoader, overview: overviewLoader, whatsnew: newsLoader, welcome: tourLoader
        })[mode] ?? compactView

        // The island hangs from the top edge like a notch: it's pushed up by `lift` so its top
        // corners are off-screen (square against the edge), and two small curves (flares)
        // blend it into the edge. Only the bottom corners are round.
        readonly property int lift: 28
        readonly property int flare: 14
        readonly property color islandColor: Theme.bg

        // The island and its two flares are drawn solid and made see-through together, so there's no seam.
        Item {
            id: back
            x: island.x - win.flare; y: 0
            width: island.width + 2 * win.flare; height: Math.max(island.bodyHeight, win.flare)
            clip: true
            opacity: Prefs.opacity
            layer.enabled: Prefs.opacity < 1
            Rectangle { x: win.flare; y: -win.lift; width: island.width; height: island.height; radius: island.radius; color: win.islandColor }
            Flare { size: win.flare; color: win.islandColor }
            Flare { x: parent.width - win.flare; size: win.flare; color: win.islandColor; mirrored: true }
        }

        Rectangle {
            id: island
            anchors.horizontalCenter: parent.horizontalCenter
            y: -win.lift
            width: Math.min(win.current.implicitWidth, win.width - 2 * win.flare - 8)
            property real bodyHeight: Math.min(win.current.implicitHeight + win.inset, win.height - 16)
            height: bodyHeight + win.lift
            radius: compactView.listed ? 24 : win.mode === "compact" || win.mode === "hover" || win.mode === "osd" ? Math.min(bodyHeight / 2, win.lift) : 26
            color: "transparent"   // drawn by `back`, which can be see-through
            clip: true

            Behavior on width { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on bodyHeight { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on radius { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }

            HoverHandler { id: hover }

            // everything inside sits below the hidden strip
            Item {
                id: body
                y: win.lift + win.inset
                width: parent.width
                height: island.bodyHeight - win.inset

            // ===== compact / hover =====
            Item {
                id: compactView
                readonly property bool wide: win.mode === "hover"
                readonly property var acts: Apps.shownActivities
                readonly property bool listed: wide && acts.length > 0   // hovering opens the list of activities
                // with a notch, both sides are as wide as the wider one, so the gap stays in the middle
                readonly property real leftPart: gap.x
                readonly property real rightPart: compactRow.implicitWidth - gap.x - gap.width
                implicitWidth: Math.max((win.notch ? win.notchW + 2 * Math.max(leftPart, rightPart) : compactRow.implicitWidth) + 28, listed ? 380 : 0)
                implicitHeight: listed ? win.bar + actCol.implicitHeight + 12 : win.bar
                width: implicitWidth; height: implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.mode === "compact" || win.mode === "hover" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton) Lumen.openStudio("themes");
                        else if (e.button === Qt.MiddleButton) Lumen.openLauncher("");
                        else Lumen.toggle("control");
                    }
                }

                RowLayout {
                    id: compactRow
                    x: win.notch ? parent.width / 2 - gap.x - gap.width / 2 : (parent.width - width) / 2
                    height: win.bar
                    spacing: 12

                    Workspaces { visible: Prefs.workspaces }

                    // album art bubble while playing
                    Rectangle {
                        visible: win.playing && Prefs.music
                        implicitWidth: 22; implicitHeight: 22; radius: 11
                        color: Theme.alpha(Theme.accent, 0.25)
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: win.player?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(44, 44)
                        }
                    }

                    Label {
                        text: Theme.time(clock.date)
                        font.pixelSize: Theme.px(14); font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                    Label {
                        visible: compactView.wide || Prefs.date
                        text: Qt.formatDateTime(clock.date, "ddd d MMM")
                        color: Theme.subtext; font.pixelSize: Theme.px(12)
                    }
                    Label {
                        visible: compactView.wide && win.player !== null && (win.player?.trackTitle ?? "") !== ""
                        text: (win.player?.trackTitle ?? "") + (win.player?.trackArtist ? " · " + win.player.trackArtist : "")
                        Layout.maximumWidth: 240
                        color: Theme.subtext; font.pixelSize: Theme.px(12)
                    }

                    Item { id: gap; visible: win.notch !== null; implicitWidth: win.notchW; implicitHeight: 1 }

                    // the focus timer
                    Item {
                        visible: Focus.on
                        implicitWidth: focusRow.implicitWidth; implicitHeight: win.bar
                        RowLayout {
                            id: focusRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Ring { size: 16; line: 2.5; value: Focus.on ? Focus.left / Focus.total : 0; color: Focus.paused ? Theme.subtext : Theme.accent }
                            Label { text: Focus.clock; color: Focus.paused ? Theme.subtext : Theme.text; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Lumen.openMenu("focus") }
                    }

                    // the newest thing a connected app is doing
                    RowLayout {
                        id: chip
                        readonly property var act: compactView.acts[0] ?? null
                        readonly property color tint: act ? Apps.toneColor(act.tone) : Theme.accent
                        visible: act !== null && !compactView.wide
                        spacing: 6
                        Ring {
                            visible: (chip.act?.progress ?? -1) >= 0
                            size: 16; line: 2.5; value: chip.act?.progress ?? 0; color: chip.tint
                        }
                        Icon { visible: (chip.act?.progress ?? -1) < 0; name: chip.act?.icon ?? ""; size: 16; filled: true; color: chip.tint }
                        Label {
                            text: chip.act ? (chip.act.until > 0 ? Apps.countdown(chip.act) : chip.act.title) : ""
                            Layout.maximumWidth: 150
                            font.pixelSize: Theme.px(12); font.features: { "tnum": 1 }
                        }
                        Label { visible: compactView.acts.length > 1; text: "+" + (compactView.acts.length - 1); color: Theme.subtext; font.pixelSize: Theme.px(11) }
                    }

                    // equalizer while playing
                    // (stepped 8 times a second: animating it smoothly redrew the island at
                    // 60 fps and took a third of a processor core the whole time music played)
                    Row {
                        id: eq
                        visible: win.playing && Prefs.music
                        spacing: 2
                        property int step: 0
                        Timer {
                            interval: 125; repeat: true
                            running: eq.visible && compactView.visible && win.visible && !win.fullscreen
                            onTriggered: eq.step++
                        }
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                width: 3; radius: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.accent
                                height: 9 + 5 * Math.sin(eq.step * (0.9 + index * 0.23) + index * 1.7)
                            }
                        }
                    }

                    RowLayout {
                        spacing: 6
                        Rectangle {
                            visible: Sys.recording
                            implicitWidth: recRow.implicitWidth + 12; implicitHeight: 20; radius: 10
                            color: Theme.alpha(Theme.red, 0.2)
                            Row {
                                id: recRow; anchors.centerIn: parent; spacing: 4
                                Rectangle {
                                    width: 8; height: 8; radius: 4; color: Theme.red; anchors.verticalCenter: parent.verticalCenter
                                    SequentialAnimation on opacity {
                                        running: Sys.recording; loops: Animation.Infinite
                                        NumberAnimation { to: 0.3; duration: 700 } NumberAnimation { to: 1; duration: 700 }
                                    }
                                }
                                Label { text: Sys.recTime; font.pixelSize: Theme.px(11); color: Theme.red; font.features: { "tnum": 1 } }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sys.toggleRecording() }
                        }
                        // the mic is in use (like a phone's privacy dot)
                        Icon {
                            visible: Sys.micApps !== ""
                            name: Sys.micMuted ? "mic_off" : "mic"; size: 16; filled: true
                            color: Sys.micMuted ? Theme.subtext : Theme.yellow
                        }
                        Icon { visible: Game.on; name: "sports_esports"; size: 16; color: Theme.subtext }
                        Icon { visible: Lumen.dnd; name: "notifications_off"; size: 16; color: Theme.subtext }
                        Icon { visible: Prefs.network; name: Sys.netIcon; size: 16; color: Theme.subtext }
                        Icon { visible: compactView.wide; name: Sys.volumeIcon; size: 16; color: Theme.subtext }
                        Icon {
                            visible: Sys.hasBattery && Prefs.battery
                            name: Sys.batteryIcon; size: 16
                            color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Theme.subtext
                        }
                        Label {
                            visible: Sys.hasBattery && Prefs.battery && (compactView.wide || Prefs.percent || Sys.batteryPct <= Math.max(20, Prefs.low))
                            text: Sys.batteryPct + "%"
                            font.pixelSize: Theme.px(12); color: Theme.subtext; font.features: { "tnum": 1 }
                        }
                    }
                }

                // hover: what every connected app is doing, with its buttons
                ColumnLayout {
                    id: actCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: win.bar + 2; leftMargin: 10; rightMargin: 10 }
                    spacing: 6
                    opacity: compactView.listed ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
                    Repeater {
                        model: compactView.wide ? compactView.acts.slice(0, 4) : []
                        ActivityCard { required property var modelData; act: modelData; Layout.fillWidth: true }
                    }
                }
            }

            // ===== osd =====
            Item {
                id: osdView
                implicitWidth: 300
                implicitHeight: 40
                width: implicitWidth; height: implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.mode === "osd" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                readonly property real value: win.osdKind === "brightness" ? Sys.brightness : (Sys.muted ? 0 : Sys.volume)

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                    spacing: 12
                    Icon {
                        name: win.osdKind === "brightness" ? "light_mode" : Sys.volumeIcon
                        size: 19; color: Theme.accent; filled: true
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6; radius: 3
                        color: Theme.alpha(Theme.text, 0.12)
                        Rectangle {
                            width: parent.width * Math.min(1, osdView.value)
                            height: parent.height; radius: 3
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: Theme.ms(120) } }
                        }
                    }
                    Label {
                        text: Math.round(osdView.value * 100)
                        font.pixelSize: Theme.px(12); font.features: { "tnum": 1 }
                        Layout.preferredWidth: 24
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            // ===== notifications: a stack, fanned out into a list on hover =====
            Item {
                id: notifView
                readonly property var list: win.onFocused ? Notifs.popups : []
                readonly property bool fanned: hover.hovered && list.length > 1
                readonly property int peeks: Math.max(0, Math.min(list.length - 1, 2))
                implicitWidth: 400
                implicitHeight: fanned ? fanCol.implicitHeight + 8
                              : topCard.implicitHeight + 8 + (peeks > 0 ? peeks * 8 + 2 : 0)
                width: implicitWidth; height: implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.mode === "notif" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }

                // stacked: older cards peek out under the newest one
                Item {
                    anchors.fill: parent
                    opacity: notifView.fanned ? 0 : 1
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                    Repeater {
                        model: notifView.peeks
                        Rectangle {
                            required property int index
                            readonly property int depth: index + 1
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: topCard.y + topCard.height - 12 + depth * 8
                            width: topCard.width - depth * 32
                            height: 14
                            radius: 7
                            z: -depth
                            color: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.09 - depth * 0.02))
                        }
                    }
                    NotifCard {
                        id: topCard
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                        n: notifView.list[0] ?? null
                        popup: true
                        color: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.11)); border.width: 0
                    }
                    Label {
                        visible: notifView.list.length > 1
                        anchors { right: topCard.right; bottom: topCard.bottom; rightMargin: 14; bottomMargin: 8 }
                        text: "+" + (notifView.list.length - 1)
                        font.pixelSize: Theme.px(10); font.weight: Font.DemiBold; color: Theme.subtext
                    }
                }

                // fanned out: every popup, newest first
                ColumnLayout {
                    id: fanCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                    spacing: 4
                    opacity: notifView.fanned ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                    Repeater {
                        model: notifView.fanned ? notifView.list : []
                        NotifCard {
                            required property var modelData
                            Layout.fillWidth: true
                            n: modelData
                            popup: true
                            color: Qt.tint(Theme.bg, Theme.alpha(Theme.text, 0.11)); border.width: 0
                        }
                    }
                }
                TapHandler { onTapped: Lumen.toggle("control") }
            }

            // ===== panels =====
            PanelSlot { id: controlLoader; name: "control"; mode: win.mode; source: "ControlPanel.qml" }
            PanelSlot { id: launcherLoader; name: "launcher"; mode: win.mode; source: "LauncherPanel.qml" }
            PanelSlot { id: studioLoader; name: "studio"; mode: win.mode; source: "StudioPanel.qml" }
            PanelSlot { id: powerLoader; name: "power"; mode: win.mode; source: "PowerPanel.qml" }
            PanelSlot { id: overviewLoader; name: "overview"; mode: win.mode; source: "OverviewPanel.qml" }
            PanelSlot { id: newsLoader; name: "whatsnew"; mode: win.mode; source: "WhatsNewPanel.qml" }
            PanelSlot { id: tourLoader; name: "welcome"; mode: win.mode; source: "WelcomePanel.qml" }
            }
        }

        // Soft accent outline while music plays. It follows the whole notch,
        // flares included, so it runs unbroken into the top edge.
        Shape {
            id: glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: win.playing && win.mode === "compact" ? 0.55 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
            readonly property real l: island.x
            readonly property real r: island.x + island.width
            readonly property real b: island.bodyHeight
            readonly property real f: win.flare
            readonly property real cr: Math.min(island.radius, island.bodyHeight - win.flare, island.width / 2)
            ShapePath {
                strokeWidth: 1.5; strokeColor: Theme.accent; fillColor: "transparent"
                capStyle: ShapePath.FlatCap; joinStyle: ShapePath.RoundJoin
                startX: glow.l - glow.f; startY: 0
                PathArc { x: glow.l; y: glow.f; radiusX: glow.f; radiusY: glow.f }
                PathLine { x: glow.l; y: glow.b - glow.cr }
                PathArc { x: glow.l + glow.cr; y: glow.b; radiusX: glow.cr; radiusY: glow.cr; direction: PathArc.Counterclockwise }
                PathLine { x: glow.r - glow.cr; y: glow.b }
                PathArc { x: glow.r; y: glow.b - glow.cr; radiusX: glow.cr; radiusY: glow.cr; direction: PathArc.Counterclockwise }
                PathLine { x: glow.r; y: glow.f }
                PathArc { x: glow.r + glow.f; y: 0; radiusX: glow.f; radiusY: glow.f }
            }
        }

        SystemClock { id: clock; precision: SystemClock.Minutes }
    }
}
