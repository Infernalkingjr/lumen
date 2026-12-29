import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "PieceRules.js" as Pieces

// The dynamic island: one pill at the edge of the screen that morphs into whatever is needed.
//   compact  → workspaces · clock · status
//   hover    → + date + now playing + what connected apps are doing
//   osd      → volume / brightness slider for a moment
//   action   → what the action button did, and the ring while it's held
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
        readonly property var player: Play.player
        readonly property bool playing: player?.isPlaying ?? false
        readonly property bool fullscreen: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false

        // ---------- what the island shows right now ----------
        property string osdKind: ""      // volume | brightness | action | ""
        readonly property var notif: onFocused ? (Notifs.popups[0] ?? null) : null
        readonly property string mode: panel !== "" ? panel
            : onFocused && Action.held > 0.3 || osdKind === "action" ? "action"
            : osdKind !== "" ? "osd"
            : notif !== null ? "notif"
            : catching.containsDrag && !shelf.dragging ? "drop"
            : hover.hovered || shelf.dragging ? "hover" : "compact"

        // ---------- a MacBook's camera notch ----------
        // Known by the exact size of the screen in pixels: [notch height, notch width with a little room].
        // When the system already keeps the notch strip black, the screen is shorter and nothing matches.
        readonly property var hyprMon: Hyprland.monitorFor(modelData)
        readonly property var notch: ({
            "3024x1964": [74, 410], "3456x2234": [74, 410], "2560x1664": [64, 366], "2880x1864": [64, 366]
        })[Prefs.place === "bottom" ? "" : (hyprMon?.width ?? 0) + "x" + (hyprMon?.height ?? 0)] ?? null
        // where it is, and whether it grows out of the edge or floats. Floating around a camera, it stays closer to the edge
        readonly property bool bottom: Prefs.place === "bottom"
        // extras: every piece a pill of its own, and a bar over the whole width. With that one, `strip` is the bar with the
        // pieces on it, and the island only grows out of it for everything else. `edge` is how far from the screen's edge it starts then
        readonly property bool pills: Extras.on("pills")
        readonly property bool wideBar: Extras.on("fullbar")
        readonly property int edge: wideBar ? bar + away : 0
        readonly property bool bodied: !(pills || wideBar) || compactView.listed || (mode !== "compact" && mode !== "hover")     // the island's own shape is there
        readonly property bool attached: Prefs.attach && !pills
        readonly property int away: attached ? 0 : notch ? 4 : 6      // between a floating island and the edge
        readonly property int notchH: notch ? Math.ceil(notch[0] / (hyprMon.scale || 1)) : 0
        readonly property int notchW: notch ? Math.ceil(notch[1] / (hyprMon.scale || 1)) : 0
        readonly property int bar: Math.max(Prefs.barSize, notchH)   // height of the closed island
        // the closed island goes around the notch, everything else starts below it
        readonly property int inset: wideBar || mode === "compact" || mode === "hover" ? 0 : Math.max(0, notchH - away, Theme.win98 && panel !== "" ? 26 : 0)

        // ---------- extras: hidden until the pointer touches the edge ----------
        // It stays while the camera is on or an app sees the screen, if that dot is on, and while an extra shows a dot (the last 30 seconds are being kept)
        readonly property var camera: Extras.on("camdot") ? Watch.camera : []
        readonly property var watched: Extras.on("camdot") ? Watch.screen : []
        readonly property bool canTuck: Extras.on("edgehide") && mode === "compact" && !Sys.recording && !camera.length && !watched.length && !Object.keys(Extras.dots).length
        property bool tucked: false
        onCanTuckChanged: if (canTuck) tuck.restart(); else { tuck.stop(); tucked = false }
        Timer { id: tuck; interval: 600; onTriggered: win.tucked = true }
        property real slide: tucked ? bar + away + 4 : 0        // how far it's past the edge
        Behavior on slide { NumberAnimation { duration: Theme.ms(260); easing.type: Easing.OutCubic } }
        readonly property bool seen: compactView.visible && visible && !fullscreen && onFocused && !tucked

        function showOsd(kind) { osdKind = kind; osdTimer.restart() }
        Timer { id: osdTimer; interval: 1600; onTriggered: win.osdKind = "" }
        Binding { target: Notifs; property: "paused"; value: hover.hovered }

        property bool armed: false   // don't flash the volume OSD at startup
        Timer { running: true; interval: 1500; onTriggered: win.armed = true }
        Connections {
            target: Sys
            function onVolumeChanged() { if (win.armed && win.onFocused) win.showOsd("volume") }
            function onMutedChanged() { if (win.armed && win.onFocused && win.osdKind !== "action") win.showOsd("volume") }
        }
        Connections {
            target: Lumen
            function onOsdRequested(kind) { if (win.onFocused) win.showOsd(kind) }
        }

        readonly property bool full: Prefs.info === "full"
        readonly property var built: !Prefs.built ? [[], []] : win.notch ? Pieces.sides(Prefs.pieces) : [Prefs.pieces, []]
        component BarText: Label { font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
        component Value: RowLayout {
            id: val
            property bool on
            property string icon
            property string text
            property color tint
            signal scrolled(int delta)
            visible: win.full && on && !Prefs.built
            spacing: 5
            Icon { name: val.icon; size: 15; filled: true; color: val.tint }
            BarText { text: val.text; color: Theme.text; Layout.maximumWidth: 110 }
            WheelHandler { onWheel: e => val.scrolled(e.angleDelta.y) }
        }

        // ---------- the layer surface ----------
        anchors { top: !win.bottom; bottom: win.bottom; left: true; right: true }
        implicitHeight: modelData.height
        exclusiveZone: Extras.on("edgehide") ? 0 : win.away + win.bar + 2
        color: "transparent"
        WlrLayershell.layer: Notifs.important ? WlrLayer.Overlay : WlrLayer.Top   // over a fullscreen game too
        WlrLayershell.namespace: "lumen-island"
        WlrLayershell.keyboardFocus: panel !== "" || answering && !settled ? WlrKeyboardFocus.Exclusive : answering ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        // a reply in a notification takes the keyboard, and then lets a click on a window have it back: that ends the reply
        readonly property bool answering: Notifs.typing !== null && mode === "notif"
        property bool settled: false
        onAnsweringChanged: { settled = false; if (answering) settle.restart(); else settle.stop() }
        Timer { id: settle; interval: 400; onTriggered: win.settled = true }
        readonly property bool typed: contentItem.Window.active
        onTypedChanged: if (!typed && answering && settled) Notifs.typing = null
        // clicks pass through everywhere except the island, unless a panel is open
        mask: Region { item: win.panel !== "" ? catcher : touch; Region { item: win.wideBar ? strip : null } }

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
            compact: compactView, hover: compactView, drop: dropView, osd: osdView, action: actionView, notif: notifView,
            control: controlLoader, launcher: launcherLoader, studio: studioLoader, power: powerLoader, overview: overviewLoader, whatsnew: newsLoader, scenes: scenesLoader, ask: askLoader, forum: forumLoader, switcher: switchLoader, welcome: tourLoader
        })[mode] ?? compactView

        // Attached, the island hangs from the edge like a notch: it reaches `lift` past the edge so the
        // corners there are off-screen, and two small curves (flares) blend it into the edge.
        // Floating, it's a shape of its own a little away from the edge.
        readonly property int lift: attached ? 28 : 0
        readonly property int flare: attached && Prefs.corners !== "square" ? 14 : 0
        readonly property color islandColor: Theme.ground

        // The island and its two flares are drawn solid and made see-through together, so there's no seam.
        Item {
            id: back
            x: island.x - win.flare
            width: island.width + 2 * win.flare; height: Math.max(island.bodyHeight, win.flare)
            y: win.attached ? (win.bottom ? win.height - height - win.edge + win.slide : win.edge - win.slide) : island.y
            clip: win.attached
            opacity: win.bodied ? Prefs.opacity : 0
            Behavior on opacity { enabled: win.pills || win.wideBar; NumberAnimation { duration: Theme.ms(180) } }
            layer.enabled: Prefs.opacity < 1
            Rectangle { x: win.flare; y: win.bottom ? 0 : -win.lift; width: island.width; height: island.height; radius: island.radius; color: win.islandColor }
            Flare { visible: win.flare > 0; size: win.flare; y: win.bottom ? parent.height - win.flare : 0; color: win.islandColor; flipped: win.bottom }
            Flare { visible: win.flare > 0; x: parent.width - win.flare; y: win.bottom ? parent.height - win.flare : 0; size: win.flare; color: win.islandColor; mirrored: true; flipped: win.bottom }
        }

        // what the pointer can touch: the island, and the gap behind it, so throwing the pointer at the edge works too
        Item {
            id: touch
            readonly property real wide: win.tucked ? Math.max(island.width, 400) : island.width
            x: Math.max(0, island.x - (wide - island.width) / 2); width: wide
            y: win.tucked ? (win.bottom ? win.height - height : 0) : win.bottom ? win.height - height - win.edge : win.edge; height: win.tucked ? 3 : win.wideBar && !win.bodied ? 0 : island.bodyHeight + win.away
            HoverHandler { id: gapHover }
            // files dragged onto the island stay on it
            DropArea {
                id: catching
                anchors.fill: parent; keys: ["text/uri-list"]
                onEntered: d => { if (shelf.dragging || !Shelf.local(d.urls).length) d.accepted = false }
                onDropped: d => { if (Shelf.add(d.urls)) { d.action = Qt.CopyAction; d.accepted = true } }
            }
            MouseArea { anchors.fill: parent; enabled: win.away > 0; onClicked: Lumen.toggle("control") }
        }

        // extra: the full-width bar
        Item {
            id: strip
            visible: win.wideBar
            x: win.attached ? 0 : win.away; width: win.width - 2 * x; height: win.bar
            y: win.bottom ? win.height - height - win.away + win.slide : win.away - win.slide
            Rectangle { anchors.fill: parent; visible: !win.pills; color: win.islandColor; opacity: Prefs.opacity; radius: win.attached ? 0 : Theme.r(height / 2); border.width: Prefs.edge && !win.attached ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16) }
            Rectangle { visible: Extras.on("battline") && Sys.hasBattery && !win.pills; anchors.bottom: win.bottom ? undefined : parent.bottom; x: win.attached ? 0 : parent.height / 2; height: 2; width: (parent.width - 2 * x) * Sys.batteryPct / 100; color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Sys.charging ? Theme.green : Theme.accent }
            HoverHandler { id: stripHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; onClicked: e => win.clicked(e.button) }
            WheelHandler { enabled: Extras.on("scrollvol"); acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => win.louder(e) }
        }
        function clicked(button) {
            if (button === Qt.RightButton) Lumen.openStudio("themes");
            else if (button === Qt.MiddleButton) { if (Extras.on("midpause")) win.player?.togglePlaying(); else Lumen.openLauncher("") }
            else Lumen.toggle("control");
        }
        // a touchpad sends many small steps
        function louder(e) { if (e.angleDelta.y) Sys.setVolume(Sys.volume + Math.max(-0.1, Math.min(0.1, e.angleDelta.y / 120 * 0.05))) }

        Rectangle {
            id: island
            readonly property real wanted: Math.min(win.current.implicitWidth, win.width - 2 * win.flare - 8)
            readonly property real side: win.attached ? win.flare + 10 : win.away
            x: win.notch || Prefs.side === "center" ? (parent.width - width) / 2 : Prefs.side === "left" ? side : parent.width - width - side
            y: win.bottom ? win.height - bodyHeight - win.away - win.edge + win.slide : win.edge + win.away - win.lift - win.slide
            width: wanted
            property real bodyHeight: Math.min(win.current.implicitHeight + win.inset, win.height - 16 - win.edge)
            height: bodyHeight + win.lift
            readonly property bool small: win.mode === "compact" || win.mode === "hover" || win.mode === "osd" || win.mode === "action"
            radius: Theme.r(compactView.listed ? 24 : small ? (win.attached ? Math.min(bodyHeight / 2, win.lift) : bodyHeight / 2) : 26)
            color: "transparent"   // drawn by `back`, which can be see-through
            clip: true

            Behavior on width { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on bodyHeight { NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on radius { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }

            // extra: scrolling anywhere on it is the volume, unless what's under the pointer takes it
            WheelHandler {
                enabled: Extras.on("scrollvol") && ["compact", "hover", "osd"].includes(win.mode)
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => win.louder(e)
            }
            HoverHandler { id: inHover }     // in here, not in `touch`: the buttons keep the pointer from anything that isn't around them
            QtObject { id: hover; readonly property bool hovered: inHover.hovered || gapHover.hovered || stripHover.hovered }

            // everything inside stays clear of the part past the edge
            Item {
                id: body
                y: win.bottom ? 0 : win.lift + win.inset
                width: parent.width
                height: island.bodyHeight - win.inset

            // ===== compact / hover =====
            Item {
                id: compactView
                readonly property bool wide: win.mode === "hover"
                readonly property var acts: Apps.shownActivities
                readonly property bool listed: wide && (acts.length > 0 || Shelf.files.length > 0)   // hovering opens the list of activities
                // with a notch, both sides are as wide as the wider one, so the gap stays in the middle
                readonly property real leftPart: gap.x
                readonly property real rightPart: compactRow.implicitWidth - gap.x - gap.width
                implicitWidth: win.wideBar ? (listed ? 380 : 240) : Math.max((win.notch ? win.notchW + 2 * Math.max(leftPart, rightPart) : compactRow.implicitWidth) + 28, listed ? 380 : 0)
                readonly property int head: win.wideBar ? 8 : win.bar          // over the list
                implicitHeight: listed ? head + actCol.implicitHeight + 12 : win.wideBar ? 1 : win.bar
                width: implicitWidth; height: implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.mode === "compact" || win.mode === "hover" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => win.clicked(e.button)
                }

                // extra: a pill behind every piece
                Item {
                    parent: compactRow.parent; x: compactRow.x; z: -1
                    Repeater {
                        model: win.pills ? compactRow.children.length : 0
                        Rectangle {
                            required property int index
                            readonly property Item of: compactRow.children[index] ?? null
                            visible: of !== null && of.visible && of.width > 1 && of !== gap && of.modelData !== "gap" && !(of.stretches ?? false)
                            x: (of?.x ?? 0) - 10; width: (of?.width ?? 0) + 20; height: win.bar; radius: Theme.r(height / 2)
                            color: win.islandColor; opacity: Prefs.opacity
                            border.width: win.lined ? 1 : 0; border.color: win.lineColor
                        }
                    }
                }
                component Stretch: Item { property bool stretches: true; property real room: 0; visible: win.wideBar && !Prefs.built && !win.notch; implicitWidth: room; implicitHeight: 1 }

                RowLayout {
                    id: compactRow
                    parent: win.wideBar ? strip : compactView
                    x: win.notch ? parent.width / 2 - gap.x - gap.width / 2 : (parent.width - width) / 2
                    height: win.bar
                    spacing: win.pills ? 28 : 12
                    // On the full-width bar the spaces take what's left: one pushes to both ends, with two what's between them is in the middle
                    function spread() {
                        if (!win.wideBar || win.notch) return;
                        const all = Array.from(children).filter(c => c.visible && !(c instanceof Repeater)), gaps = all.filter(c => c.stretches === true), most = strip.width - (win.pills ? 20 : 28);
                        if (!gaps.length) return;
                        const wide = l => l.reduce((n, c) => n + (c.stretches ? 0 : c.implicitWidth) + spacing, 0), left = most - wide(all) + spacing;
                        if (gaps.length === 1) { gaps[0].room = Math.max(0, left); return }
                        const a = all.indexOf(gaps[0]), z = all.indexOf(gaps[1]), first = Math.max(0, Math.min(left, most / 2 - wide(all.slice(0, a)) - (wide(all.slice(a + 1, z)) - spacing) / 2 - spacing));
                        gaps[0].room = first; for (const g of gaps.slice(1)) g.room = Math.max(0, left - first) / (gaps.length - 1);
                    }
                    onImplicitWidthChanged: if (win.wideBar) Qt.callLater(spread)
                    onParentChanged: Qt.callLater(spread)
                    onSpacingChanged: Qt.callLater(spread)
                    Connections { target: strip; function onWidthChanged() { Qt.callLater(compactRow.spread) } }

                    Workspaces { visible: !Prefs.built && (Prefs.workspaces || compactView.wide) }
                    Stretch {}

                    // album art bubble while playing
                    Rectangle {
                        visible: Play.shown && Prefs.music && !Prefs.built
                        implicitWidth: 22; implicitHeight: 22; radius: 11
                        color: Theme.alpha(Theme.accent, 0.25)
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: win.player?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(44, 44)
                        }
                        Icon { anchors.centerIn: parent; visible: !Prefs.original && !(win.player?.trackArtUrl); name: "music_note"; size: 14; color: Theme.accent }
                    }

                    BarText { visible: !Prefs.built && Prefs.day && !compactView.wide && !Prefs.date; text: Qt.formatDateTime(clock.date, "ddd"); color: Theme.subtext }
                    BarText {
                        visible: !Prefs.built
                        text: Theme.time(clock.date, false, (Prefs.seconds && !LowPower.on))
                        font.pixelSize: Theme.barPx(14); font.weight: Font.Bold; color: rolling.active ? "transparent" : Theme.text
                        Loader { id: rolling; active: Extras.on("rollnums") && !(Prefs.seconds && !LowPower.on); sourceComponent: RollText { text: rolling.parent.text; font: rolling.parent.font } }
                    }
                    BarText {
                        visible: !Prefs.built && (compactView.wide || Prefs.date)
                        text: Qt.formatDateTime(clock.date, "ddd d MMM")
                        color: Theme.subtext; font.pixelSize: Theme.barPx(12)
                    }
                    BarText {
                        visible: !Prefs.built && compactView.wide && win.player !== null && (win.player?.trackTitle ?? "") !== ""
                        text: (win.player?.trackTitle ?? "") + (win.player?.trackArtist ? " · " + win.player.trackArtist : "")
                        Layout.maximumWidth: 240
                        color: Theme.subtext; font.pixelSize: Theme.barPx(12)
                    }

                    Stretch {}

                    // a bar built by hand, around the camera if there is one
                    Repeater { model: win.built[0]; BarPiece { now: clock.date; live: win.seen; stretches: modelData === "gap" && win.wideBar && !win.notch } }
                    Item { id: gap; visible: win.notch !== null; implicitWidth: win.notchW; implicitHeight: 1 }
                    Repeater { model: win.built[1]; BarPiece { now: clock.date; live: win.seen; stretches: modelData === "gap" && win.wideBar && !win.notch } }

                    // the focus timer
                    Item {
                        visible: Focus.on
                        implicitWidth: focusRow.implicitWidth; implicitHeight: win.bar
                        RowLayout {
                            id: focusRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Ring { size: 16; line: 2.5; value: Focus.on ? Focus.left / Focus.total : 0; color: Focus.paused ? Theme.subtext : Theme.accent }
                            BarText { text: Focus.clock; color: Focus.paused ? Theme.subtext : Theme.text; font.pixelSize: Theme.barPx(12); font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Lumen.openMenu("focus") }
                    }

                    // the newest thing a connected app is doing
                    RowLayout {
                        id: chip
                        readonly property var act: compactView.acts[0] ?? null
                        readonly property color tint: act ? Apps.toneColor(act.tone) : Theme.accent
                        visible: act !== null && !compactView.wide && !(Focus.on && second.act)
                        spacing: 6
                        Ring {
                            visible: (chip.act?.progress ?? -1) >= 0
                            size: 16; line: 2.5; value: chip.act?.progress ?? 0; color: chip.tint
                        }
                        Icon { visible: (chip.act?.progress ?? -1) < 0; name: chip.act?.icon ?? ""; size: 16; filled: true; color: chip.tint }
                        BarText {
                            text: chip.act ? (chip.act.until > 0 ? Apps.countdown(chip.act) : chip.act.title) : ""
                            Layout.maximumWidth: 150
                            font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 }
                        }
                        BarText { readonly property int more: compactView.acts.length - (second.act ? 2 : 1); visible: more > 0; text: "+" + more; color: Theme.subtext; font.pixelSize: Theme.barPx(11) }
                    }

                    // the bars of the original look
                    // (stepped 8 times a second: animating it smoothly redrew the island at
                    // 60 fps and took a third of a processor core the whole time music played)
                    Row {
                        id: eq
                        visible: win.playing && Prefs.music && Prefs.original && !Prefs.built
                        spacing: 2
                        property int step: 0
                        Timer {
                            interval: 125; repeat: true
                            running: eq.visible && compactView.visible && win.visible && !win.fullscreen && !LowPower.on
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

                    // hum is open, but paused
                    Icon { visible: Play.shown && !win.playing && Prefs.music && !Prefs.built; name: "pause"; size: 14; color: Theme.accent }

                    // bars that follow the music
                    Wave { visible: win.playing && Prefs.music && !Prefs.original && !Prefs.built; on: visible && compactView.visible && win.visible && !win.fullscreen && win.onFocused }

                    // new messages on the forum
                    Item {
                        visible: Forum.unread > 0
                        implicitWidth: forumRow.implicitWidth; implicitHeight: win.bar
                        RowLayout {
                            id: forumRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Icon { name: "forum"; size: 15; filled: true; color: Theme.accent }
                            BarText { text: Math.min(Forum.unread, 99); color: Theme.text }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Forum.openNew() }
                    }

                    // files waiting on the island
                    RowLayout {
                        visible: Shelf.files.length > 0 && !compactView.wide
                        spacing: 4
                        Icon { name: "inbox"; size: 15; filled: true; color: Theme.accent }
                        BarText { text: Shelf.files.length; color: Theme.text }
                    }

                    RowLayout {
                        spacing: 6
                        visible: (!win.full && !Prefs.built) || Sys.recording || Sys.micApps !== "" || Game.on || LowPower.on || Lumen.dnd || Notifs.hush !== "" || win.camera.length > 0 || win.watched.length > 0 || dots.count > 0 || (Prefs.layout && !Prefs.built && Keyboard.code !== "")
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
                                BarText { text: Sys.recTime; font.pixelSize: Theme.barPx(11); color: Theme.red; font.features: { "tnum": 1 } }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sys.toggleRecording() }
                        }
                        // the mic is in use (like a phone's privacy dot)
                        Icon {
                            visible: Sys.micApps !== ""
                            name: Sys.micMuted ? "mic_off" : "mic"; size: 16; filled: true
                            color: Sys.micMuted ? Theme.subtext : Theme.yellow
                        }
                        // extra: the camera is on, or an app sees the screen. A dot, and which app once you point at it
                        component Seen: Item {
                            id: eye
                            property var who
                            property string icon
                            property color tint
                            visible: who.length > 0
                            implicitWidth: compactView.wide ? eyeRow.implicitWidth : 9; implicitHeight: 20
                            Rectangle { visible: !compactView.wide; anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: eye.tint }
                            Row {
                                id: eyeRow
                                visible: compactView.wide; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                Icon { anchors.verticalCenter: parent.verticalCenter; name: eye.icon; size: 16; filled: true; color: eye.tint }
                                BarText { anchors.verticalCenter: parent.verticalCenter; text: eye.who.join(", "); width: Math.min(implicitWidth, 160); color: eye.tint }
                            }
                        }
                        Seen { who: win.camera; icon: "videocam"; tint: Theme.red }
                        Seen { who: win.watched; icon: "screen_share"; tint: Theme.magenta }
                        Icon { visible: Notifs.hush !== "" && !Lumen.dnd; name: "notifications_paused"; size: 16; color: Theme.subtext }
                        Repeater {       // what an extra is doing
                            id: dots
                            model: Object.values(Extras.dots)
                            Icon { id: dot; required property var modelData; name: modelData.icon; size: 16; filled: true; color: Apps.toneColor(modelData.tone)
                                   MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: !!dot.modelData.what; cursorShape: Qt.PointingHandCursor; onClicked: Extras.perform(dot.modelData.id, dot.modelData.what) } }
                        }
                        Icon { visible: LowPower.on; name: "energy_savings_leaf"; size: 16; color: Theme.green }
                        Icon { visible: Game.on; name: "sports_esports"; size: 16; color: Theme.subtext }
                        Icon { visible: Lumen.dnd; name: "notifications_off"; size: 16; color: Theme.subtext }
                        Icon { visible: !Prefs.built && !win.full && (Prefs.network || compactView.wide); name: Sys.netIcon; size: 16; color: Theme.subtext }
                        Icon { visible: !Prefs.built && !win.full && compactView.wide; name: Sys.volumeIcon; size: 16; color: Theme.subtext }
                        BarText { visible: !Prefs.built && Prefs.layout && Keyboard.code !== ""; text: Keyboard.code; color: Theme.subtext }
                        Icon {
                            visible: !Prefs.built && Sys.hasBattery && Prefs.battery && !win.full && (Prefs.info !== "text" || compactView.wide || Sys.charging)
                            name: Sys.batteryIcon; size: 16
                            color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Theme.subtext
                        }
                        BarText {
                            visible: !Prefs.built && Sys.hasBattery && Prefs.battery && !win.full && (compactView.wide || Prefs.percent || Sys.batteryPct <= Math.max(20, Prefs.low))
                            text: Sys.batteryPct + "%"
                            font.pixelSize: Theme.barPx(12); color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Theme.subtext
                        }
                    }

                    // everything, each with its own colour
                    Value { on: Sys.hasBattery && Prefs.battery; icon: Sys.batteryIcon; tint: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Theme.green; text: Sys.batteryPct + "%" }
                    Value { on: true; icon: Sys.volumeIcon; tint: Theme.text; text: Math.round(Sys.volume * 100) + "%"; onScrolled: d => Sys.setVolume(Sys.volume + (d > 0 ? 0.05 : -0.05)) }
                    Value { on: Prefs.network; icon: Sys.netIcon; tint: Theme.blue; text: Sys.netType === "wifi" ? Sys.ssid : Sys.netType === "ethernet" ? "Wired" : "Off" }
                    Value { on: Weather.ready; icon: "partly_cloudy_day"; tint: Theme.cyan; text: Weather.temp }
                    Value { on: Notifs.history.length > 0; icon: "notifications"; tint: Theme.yellow; text: Notifs.history.length }
                    Value { on: Sys.hasBrightness; icon: "light_mode"; tint: Theme.subtext; text: Math.round(Sys.brightness * 100) + "%"; onScrolled: d => Sys.setBrightness(Math.max(0.05, Sys.brightness + (d > 0 ? 0.05 : -0.05))) }

                    // hidden windows: click one to bring it back
                    Row {
                        visible: Hidden.wins.length > 0
                        spacing: 4
                        Repeater {
                            model: Hidden.wins.slice(-4)
                            Image {
                                id: hid
                                required property var modelData
                                width: 18; height: 18; sourceSize: Qt.size(36, 36)
                                source: Hidden.icon(Hidden.app(modelData))
                                opacity: hidMouse.containsMouse ? 1 : 0.65
                                MouseArea { id: hidMouse; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Hidden.show(hid.modelData.address) }
                            }
                        }
                        BarText { visible: Hidden.wins.length > 4; text: "+" + (Hidden.wins.length - 4); color: Theme.subtext; font.pixelSize: Theme.barPx(11) }
                    }
                }

                // hover: what every connected app is doing, with its buttons
                ColumnLayout {
                    id: actCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: compactView.head + 2; leftMargin: 10; rightMargin: 10 }
                    spacing: 6
                    opacity: compactView.listed ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
                    ShelfRow { id: shelf; visible: Shelf.files.length > 0; Layout.fillWidth: true }
                    Repeater {
                        model: compactView.wide ? compactView.acts.slice(0, 4) : []
                        ActivityCard { required property var modelData; act: modelData; Layout.fillWidth: true }
                    }
                }
            }

            // ===== files over the island =====
            Item {
                id: dropView
                implicitWidth: 320; implicitHeight: 92
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: win.mode === "drop" ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                Rectangle { anchors { fill: parent; margins: 8 } radius: Theme.r(18); color: Theme.alpha(Theme.accent, 0.12); border.width: 1.5; border.color: Theme.alpha(Theme.accent, 0.6) }
                Column {
                    anchors.centerIn: parent; spacing: 4
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "inbox"; size: 26; filled: true; color: Theme.accent }
                    Label { text: "Drop it here to carry it"; font.weight: Font.DemiBold }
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

            // ===== the action button =====
            Item {
                id: actionView
                readonly property bool on: win.mode === "action"
                readonly property bool holding: Action.held > 0
                implicitWidth: holding ? 84 : Math.min(340, actionText.implicitWidth + 74)
                implicitHeight: 44
                width: implicitWidth; height: implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: on ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                Item {
                    id: actionIcon
                    width: 30; height: 30
                    x: actionView.holding ? (parent.width - width) / 2 : 14
                    anchors.verticalCenter: parent.verticalCenter
                    Ring { visible: actionView.holding; anchors.centerIn: parent; size: 28; value: Action.held }
                    Icon { visible: !actionView.holding; anchors.centerIn: parent; name: Action.icon; size: 22; filled: true; color: Theme.accent }
                }
                Label {
                    id: actionText
                    visible: !actionView.holding
                    x: 52; width: parent.width - x - 18; anchors.verticalCenter: parent.verticalCenter
                    text: Action.text; font.weight: Font.DemiBold
                }
                SequentialAnimation {
                    id: pop
                    ScriptAction { script: actionIcon.scale = 0.3 }
                    NumberAnimation { target: actionIcon; property: "scale"; to: 1; duration: Theme.ms(420); easing.type: Easing.OutBack; easing.overshoot: 3 }
                }
                Connections { target: Lumen; function onOsdRequested(kind) { if (kind === "action") pop.restart() } }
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
                            color: Qt.tint(Theme.ground, Theme.alpha(Theme.text, 0.09 - depth * 0.02))
                        }
                    }
                    NotifCard {
                        id: topCard
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                        n: notifView.list[0] ?? null
                        popup: true
                        color: Qt.tint(Theme.ground, Theme.alpha(Theme.text, 0.11)); border.width: 0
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
                            color: Qt.tint(Theme.ground, Theme.alpha(Theme.text, 0.11)); border.width: 0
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
            PanelSlot { id: scenesLoader; name: "scenes"; mode: win.mode; source: "ScenesPanel.qml" }
            PanelSlot { id: askLoader; name: "ask"; mode: win.mode; source: "AskPanel.qml" }
            PanelSlot { id: forumLoader; name: "forum"; mode: win.mode; source: "ForumPanel.qml" }
            PanelSlot { id: switchLoader; name: "switcher"; mode: win.mode; source: "SwitcherPanel.qml" }
            PanelSlot { id: tourLoader; name: "welcome"; mode: win.mode; source: "WelcomePanel.qml" }
            }
        }

        // extra: what else is going on, in a dot next to the island
        Rectangle {
            id: second
            readonly property var act: !Extras.on("seconddot") || win.wideBar || win.pills ? null : compactView.acts[Focus.on ? 0 : 1] ?? null
            readonly property bool there: act !== null && win.mode === "compact" && win.onFocused
            readonly property color tint: act ? Apps.toneColor(act.tone) : Theme.accent
            readonly property real away: win.flare + 6
            width: win.bar - (win.attached ? 6 : 0); height: width; radius: Theme.r(width / 2); color: win.islandColor
            x: Prefs.side === "right" && !win.notch ? island.x - width - away : island.x + island.width + away
            y: win.bottom ? win.height - height - (win.attached ? 3 : win.away) + win.slide : (win.attached ? 3 : win.away) - win.slide
            opacity: there ? Prefs.opacity : 0; scale: there ? 1 : 0.4; visible: opacity > 0
            border.width: Prefs.edge ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16)
            Behavior on opacity { NumberAnimation { duration: Theme.ms(200) } }
            Behavior on scale { NumberAnimation { duration: Theme.ms(320); easing.type: Easing.OutBack } }
            Ring { visible: (second.act?.progress ?? -1) >= 0; anchors.centerIn: parent; size: parent.width - 6; line: 2.5; value: second.act?.progress ?? 0; color: second.tint }
            Icon { anchors.centerIn: parent; name: second.act?.icon || "circle"; size: 15; filled: true; color: second.tint }
        }

        // extra: the battery along the island's outline
        Loader {
            id: battline
            readonly property bool here: Extras.on("battline") && Sys.hasBattery && !win.wideBar && !win.pills
            active: here; source: here ? "BatteryLine.qml" : ""
            x: island.x; width: island.width; height: island.bodyHeight
            y: win.attached ? (win.bottom ? win.height - height + win.slide : -win.slide) : island.y
            opacity: win.mode === "compact" || win.mode === "hover" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
            transform: Scale { origin.y: battline.height / 2; yScale: win.attached && win.bottom ? -1 : 1 }
            Binding { target: battline.item; property: "attached"; value: win.attached; when: battline.item !== null }
            Binding { target: battline.item; property: "corner"; value: island.radius; when: battline.item !== null }
            Binding { target: battline.item; property: "flare"; value: win.flare; when: battline.item !== null }
        }

        // The outline: soft accent while music plays, or a thin line when that's chosen. Attached, it
        // follows the flares too, so it runs unbroken into the edge.
        readonly property bool singing: playing && Prefs.music && mode === "compact"
        readonly property color lineColor: singing ? Theme.alpha(Theme.accent, 0.55) : Theme.alpha(Theme.text, 0.16)
        readonly property bool lined: (singing || Prefs.edge) && !battline.here
        Rectangle {
            anchors.fill: island
            radius: island.radius; color: "transparent"
            border.width: singing_ ? 1.5 : 1; border.color: win.lineColor
            readonly property bool singing_: win.singing
            opacity: !win.attached && win.lined && win.bodied ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
        }
        Shape {
            id: glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: win.attached && win.lined && win.bodied ? 1 : 0
            visible: opacity > 0
            transform: [Translate { y: win.edge - win.slide }, Scale { origin.y: win.height / 2; yScale: win.bottom ? -1 : 1 }]
            Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
            readonly property real l: island.x
            readonly property real r: island.x + island.width
            readonly property real b: island.bodyHeight
            readonly property real f: win.flare
            readonly property real cr: Math.min(island.radius, island.bodyHeight - win.flare, island.width / 2)
            ShapePath {
                strokeWidth: win.singing ? 1.5 : 1; strokeColor: win.lineColor; fillColor: "transparent"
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

        // extras that dress the island up
        Repeater { model: Extras.skins.map(e => e.skin); Loader { required property string modelData; anchors.fill: parent; z: item?.below ? -1 : 0; Component.onCompleted: setSource("extras/" + modelData, { win: win, island: island }) } }

        SystemClock { id: clock; precision: Prefs.seconds && !LowPower.on && !win.fullscreen && !Lumen.islandHidden ? SystemClock.Seconds : SystemClock.Minutes }
    }
}
