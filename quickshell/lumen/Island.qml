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
        visible: (!Lumen.islandHidden && !(other === "none" && mode === "compact")) || Lumen.panel !== "" || Notifs.important || panel === "password"

        readonly property bool onFocused: Lumen.focusedScreen() === modelData
        // the password prompt goes before everything, and stays on its screen
        readonly property string panel: Prompt.on ? (Prompt.screen === modelData.name ? "password" : "") : onFocused ? Lumen.panel : ""
        readonly property var player: Play.player
        readonly property bool playing: player?.isPlaying ?? false
        readonly property bool fullscreen: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false
        // extra: another island on the other screens. `pieces` is what's on this one
        readonly property string other: Extras.on("perscreen") && Quickshell.screens.length > 1 && !Tricks.isMain(modelData) ? Extras.opt("perscreen", "others") : ""
        readonly property var pieces: Tricks.others[other] ?? Prefs.pieces
        readonly property bool built: pieces.length > 0
        // pointing at a bar built by hand adds what isn't on it. A full-width one has no room that moves
        function adds(...any) { return !built || (mode === "hover" && !wideBar && !any.some(p => pieces.includes(p))) }

        // ---------- what the island shows right now ----------
        property string osdKind: ""      // volume | brightness | action | ""
        readonly property var notif: onFocused ? (Notifs.popups[0] ?? null) : null
        readonly property string mode: panel !== "" ? panel
            : onFocused && Action.held > 0.3 || osdKind === "action" ? "action"
            : osdKind !== "" ? "osd"
            : notif !== null ? "notif"
            : catching.containsDrag && !shelf.dragging ? "drop"
            : (hover.hovered && !grip.busy) || shelf.dragging ? "hover" : "compact"

        // ---------- a MacBook's camera notch ----------
        // Known by the exact size of the screen in pixels: [notch height, notch width with a little room].
        // When the system already keeps the notch strip black, the screen is shorter and nothing matches.
        readonly property var hyprMon: Hyprland.monitorFor(modelData)
        readonly property var notch: Prefs.place === "bottom" || upright ? null : Pieces.camera(hyprMon?.width ?? 0, hyprMon?.height ?? 0)
        // where it is, and whether it grows out of the edge or floats. Floating around a camera, it stays closer to the edge
        readonly property bool bottom: Prefs.place === "bottom" && !upright
        // extras: every piece a pill of its own, and a bar over the whole width. With that one, `strip` is the bar with the
        // pieces on it, and the island only grows out of it for everything else. `edge` is how far from the screen's edge it starts then
        readonly property bool pills: Extras.on("pills") && !upright && !thirds
        readonly property bool thirds: Extras.on("thirds") && !upright      // the same bar, but only what's under its left, middle and right part is drawn
        readonly property bool wideBar: (Extras.on("fullbar") || thirds) && !upright
        // extra: standing up at the left or right edge. `flat` is the island as if it hung from the top: the shapes are drawn like that and turned
        readonly property bool upright: Extras.on("standing")
        readonly property bool east: upright && Extras.opt("standing", "edge") === "right"
        readonly property int edge: wideBar ? bar + away + (thirds && hung ? 6 : 0) : 0
        readonly property bool bodied: !(pills || wideBar) || compactView.listed || (mode !== "compact" && mode !== "hover")     // the island's own shape is there
        readonly property bool hung: Prefs.attach && !pills                // the bar, and
        readonly property bool attached: hung && !thirds                   // the island: under three small ones there's nothing for it to hang from
        readonly property int away: hung ? 0 : notch ? 4 : 6      // between a floating island and the edge
        readonly property int notchH: notch ? Math.ceil(notch[0] / (hyprMon.scale || 1)) : 0
        readonly property int notchW: notch ? Math.ceil(notch[1] / (hyprMon.scale || 1)) : 0
        readonly property int bar: Math.max(Prefs.barSize, notchH)   // height of the closed island
        // the closed island goes around the notch, everything else starts below it
        readonly property int inset: wideBar || upright || mode === "compact" || mode === "hover" ? 0 : Math.max(0, notchH - away, panel === "" ? 0 : Theme.win98 ? 26 : Theme.wears.head ?? 0)

        // ---------- extra: only a sliver while a window fills the screen ----------
        readonly property bool short_: Extras.on("fullshort") && fullscreen && !Lumen.islandHidden && !upright && !wideBar
        readonly property bool sliver: short_ && mode === "compact"
        readonly property bool sliverClock: Extras.opt("fullshort", "what") === "clock"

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
        readonly property bool seen: compactView.visible && visible && (!fullscreen || short_) && onFocused && !tucked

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
        readonly property var sides: !built ? [[], []] : win.notch ? Pieces.sides(pieces) : [upright ? [] : pieces, []]
        component BarText: Label { font.family: Theme.bar; font.pixelSize: Theme.barPx(12); font.features: { "tnum": 1 } }
        component Value: RowLayout {
            id: val
            property bool on
            property string icon
            property string text
            property color tint
            signal scrolled(int delta)
            visible: win.full && on && !win.built
            spacing: 5
            Icon { name: val.icon; size: 15; filled: true; color: val.tint }
            BarText { text: val.text; color: Theme.text; Layout.maximumWidth: 110 }
            WheelHandler { onWheel: e => val.scrolled(e.angleDelta.y) }
        }

        // ---------- the layer surface ----------
        anchors { top: !win.bottom; bottom: win.bottom || win.upright; left: !win.east; right: win.east || !win.upright }
        implicitHeight: modelData.height; implicitWidth: modelData.width
        exclusiveZone: Extras.on("edgehide") ? 0 : win.away + win.bar + 2
        color: "transparent"
        WlrLayershell.layer: Notifs.important || short_ || panel === "password" ? WlrLayer.Overlay : WlrLayer.Top   // over a fullscreen game too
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
        mask: Region { item: win.panel !== "" || grip.wants ? catcher : grip.gone ? null : touch; Region { item: win.wideBar ? strip : null } }

        MouseArea {
            id: catcher
            anchors.fill: parent
            enabled: win.panel !== ""
            onClicked: if (win.panel !== "password") Lumen.close()
        }
        // only there while a panel is: a Shortcut left over when Lumen quits is taken down after Qt's
        // list of shortcuts, and that crashes
        Loader { active: win.panel !== "" && win.panel !== "password"; sourceComponent: Component { Item { Shortcut { sequence: "Escape"; onActivated: Lumen.close() } } } }

        // ---------- the island ----------
        readonly property Item current: ({
            compact: compactView, hover: compactView, drop: dropView, osd: osdView, action: actionView, notif: notifView,
            control: controlLoader, launcher: launcherLoader, studio: studioLoader, power: powerLoader, zen: zenLoader, overview: overviewLoader, whatsnew: newsLoader, scenes: scenesLoader, ask: askLoader, forum: forumLoader, switcher: switchLoader, welcome: tourLoader, arrange: arrangeLoader, password: passwordLoader
        })[mode] ?? compactView

        // extra: a size for each panel. Never bigger than the screen has room for
        readonly property bool sized: Extras.on("panelsize") && panel !== "" && panel !== "password" && mode === panel
        readonly property real grow: { if (!sized) return 1; const w = PanelSizes.of(panel), c = current; return w <= 1 ? w : Math.max(1, Math.min(w, (height - 16 - edge - inset) / Math.max(1, c.implicitHeight), (width - 2 * flare - 8) / Math.max(1, c.implicitWidth))) }

        // Attached, the island hangs from the edge like a notch: it reaches `lift` past the edge so the
        // corners there are off-screen, and two small curves (flares) blend it into the edge.
        // Floating, it's a shape of its own a little away from the edge.
        readonly property int lift: attached ? 28 : 0
        readonly property int flare: attached && Prefs.corners !== "square" ? (sliver && !sliverClock ? 0 : 14) : 0
        readonly property color islandColor: Theme.ground

        // what the pointer can touch: the island, and the gap behind it, so throwing the pointer at the edge works too
        Item {
            id: touch
            readonly property real wide: win.tucked ? Math.max(flat.width, 400) : flat.width       // along the edge
            readonly property real deep: win.tucked ? 3 : win.wideBar && !win.bodied ? 0 : flat.bodyHeight + win.away
            x: win.upright ? (win.east ? win.width - width : 0) : Math.max(0, island.x - (wide - island.width) / 2); width: win.upright ? deep : wide
            y: win.upright ? Math.max(0, island.y - (wide - island.height) / 2) : win.tucked ? (win.bottom ? win.height - height : 0) : win.bottom ? win.height - height - win.edge : win.edge; height: win.upright ? wide : deep
            HoverHandler { id: gapHover }
            // files dragged onto the island stay on it
            DropArea {
                id: catching
                anchors.fill: parent; keys: ["text/uri-list"]
                onEntered: d => { if (shelf.dragging || !Shelf.local(d.urls).length) d.accepted = false }
                onDropped: d => { if (Shelf.add(d.urls)) { d.action = Qt.CopyAction; d.accepted = true } }
            }
            MouseArea { anchors.fill: parent; enabled: win.away > 0; onClicked: win.clicked(Qt.LeftButton) }
        }

        // extra: the full-width bar
        Item {
            id: strip
            visible: win.wideBar
            x: win.hung ? 0 : win.away; width: win.width - 2 * x; height: win.bar
            y: win.bottom ? win.height - height - win.away + win.slide : win.away - win.slide
            Rectangle { anchors.fill: parent; visible: !win.pills && !win.thirds; color: win.islandColor; opacity: Prefs.opacity; radius: win.attached ? 0 : Theme.r(height / 2); border.width: Prefs.edge && !win.attached ? 1 : 0; border.color: Theme.alpha(Theme.text, 0.16) }
            Loader { active: win.thirds; anchors.fill: parent; source: active ? "Thirds.qml" : ""; onLoaded: { item.win = win; item.row = compactRow } }
            Rectangle { visible: Extras.on("battline") && Sys.hasBattery && !win.pills && !win.thirds; anchors.bottom: win.bottom ? undefined : parent.bottom; x: win.attached ? 0 : parent.height / 2; height: 2; width: (parent.width - 2 * x) * Sys.batteryPct / 100; color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Sys.charging ? Theme.green : Theme.accent }
            HoverHandler { id: stripHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; onClicked: e => win.clicked(e.button) }
            WheelHandler { enabled: Extras.on("scrollvol"); acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => win.louder(e) }
        }
        IslandGrip { id: grip; win: win }
        function pressed_(on) { grip.press(on) }
        IslandLean { id: leaning; win: win }
        function clicked(button) {
            if (grip.took) return;       // that was a hold
            if (button === Qt.RightButton) Lumen.openStudio("themes");
            else if (button === Qt.MiddleButton) { if (Extras.on("midpause")) win.player?.togglePlaying(); else Lumen.openLauncher("") }
            // extra: a second click does something else, so the first one waits a moment for it
            else if (!Extras.on("doubleclick") || Lumen.panel !== "") Lumen.toggle("control");
            else if (once.running) { once.stop(); Action.act(Extras.opt("doubleclick", "what")) }
            else once.restart();
        }
        Timer { id: once; interval: 260; onTriggered: Lumen.toggle("control") }
        // a touchpad sends many small steps
        function louder(e) { if (e.angleDelta.y) Sys.setVolume(Sys.volume + Math.max(-0.1, Math.min(0.1, e.angleDelta.y / 120 * 0.05))) }

        // The outline: soft accent while music plays, or a thin line when that's chosen. Attached, it
        // follows the flares too, so it runs unbroken into the edge.
        readonly property bool singing: playing && Prefs.music && mode === "compact"
        readonly property color lineColor: singing ? Theme.alpha(Theme.accent, 0.55) : Theme.alpha(Theme.text, 0.16)
        readonly property bool lined: (singing || Prefs.edge) && !battline.here

        readonly property var skins: sliver ? [] : Extras.skins.map(e => e.skin).filter(f => !upright || f === "GlassRim.qml" || f === "Win98.qml")
        // Everything that is the island, so it can be squeezed, leant and thrown as one
        Item {
        id: whole
        anchors.fill: parent
        transform: [Scale { origin.x: island.x + island.width / 2; origin.y: win.upright ? island.y + island.height / 2 : win.bottom ? win.height : 0; xScale: grip.wide; yScale: grip.tall },
                    Matrix4x4 { matrix: { const k = win.bottom ? -leaning.lean : leaning.lean, y = win.bottom ? win.height : 0; return leaning.lean === 0 ? Qt.matrix4x4() : Qt.matrix4x4(1, k, 0, -k * y, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) } },
                    Translate { x: grip.dx; y: grip.dy }]

        // How it would be at the top edge. Standing up, that's turned to the side: `along` the edge and away from it
        Item {
            id: flat
            readonly property real bodyHeight: win.upright ? island.width - win.lift : island.bodyHeight
            readonly property real radius: island.radius
            readonly property bool small: island.small
            x: !win.upright ? island.x : win.east ? island.y : win.height - island.y - island.height
            y: win.upright ? win.away - win.lift - win.slide : island.y
            width: win.upright ? island.height : island.width; height: win.upright ? island.width : island.height
        }
        component Turned: Item { width: win.upright ? win.height : win.width; height: win.upright ? win.width : win.height; anchors.centerIn: parent; rotation: !win.upright ? 0 : win.east ? 90 : -90 }
        Turned {
        // The island and its two flares are drawn solid and made see-through together, so there's no seam.
        Item {
            id: back
            x: flat.x - win.flare
            width: flat.width + 2 * win.flare; height: Math.max(flat.bodyHeight, win.flare)
            y: win.attached ? (win.bottom ? win.height - height - win.edge + win.slide : win.edge - win.slide) : flat.y
            clip: win.attached
            opacity: win.bodied ? Prefs.opacity : 0
            Behavior on opacity { enabled: win.pills || win.wideBar; NumberAnimation { duration: Theme.ms(180) } }
            layer.enabled: Prefs.opacity < 1
            Rectangle { x: win.flare; y: win.bottom ? 0 : -win.lift; width: flat.width; height: flat.height; radius: island.radius; color: win.islandColor }
            Flare { visible: win.flare > 0; size: win.flare; y: win.bottom ? parent.height - win.flare : 0; color: win.islandColor; flipped: win.bottom }
            Flare { visible: win.flare > 0; x: parent.width - win.flare; y: win.bottom ? parent.height - win.flare : 0; size: win.flare; color: win.islandColor; mirrored: true; flipped: win.bottom }
        }

        }

        Rectangle {
            id: island
            readonly property real wanted: win.upright ? Math.min(win.current.implicitWidth * win.grow, win.width - 16) + win.lift : Math.min(win.current.implicitWidth * win.grow, win.width - 2 * win.flare - 8)
            readonly property real side: win.attached ? win.flare + 10 : win.away
            x: win.upright ? (win.east ? win.width - width - win.away + win.lift + win.slide : win.away - win.lift - win.slide) : win.notch || Prefs.side === "center" ? (parent.width - width) / 2 : Prefs.side === "left" ? side : parent.width - width - side
            y: win.upright ? Math.round((win.height - height) / 2) : win.bottom ? win.height - bodyHeight - win.away - win.edge + win.slide : win.edge + win.away - win.lift - win.slide
            width: wanted
            property real bodyHeight: Math.min(win.current.implicitHeight * win.grow + win.inset, win.height - 16 - win.edge) + grip.pull
            height: bodyHeight + (win.upright ? 0 : win.lift)
            readonly property bool small: win.mode === "compact" || win.mode === "hover" || win.mode === "osd" || win.mode === "action"
            radius: Theme.r(compactView.listed ? 24 : small ? win.upright ? (win.attached ? Math.min(win.bar / 2, win.lift) : win.bar / 2) : (win.attached ? Math.min(bodyHeight / 2, win.lift) : Math.min(bodyHeight / 2, 26)) : 26)
            color: "transparent"   // drawn by `back`, which can be see-through
            clip: true

            Behavior on width { enabled: !sizer.busy; NumberAnimation { duration: Theme.ms(Motion.grow); easing.type: Motion.on ? Easing.OutQuint : Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on bodyHeight { enabled: !grip.busy && !sizer.busy; NumberAnimation { duration: Theme.ms(Motion.grow); easing.type: Motion.on ? Easing.OutQuint : Easing.OutBack; easing.overshoot: 0.9 } }
            Behavior on radius { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }

            // extra: scrolling anywhere on it is the volume, unless what's under the pointer takes it
            WheelHandler {
                enabled: Extras.on("scrollvol") && ["compact", "hover", "osd"].includes(win.mode)
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => win.louder(e)
            }
            // extras: pulled, thrown, shaken, held or squeezed
            DragHandler { id: dragging; target: null; enabled: grip.drags && ["compact", "hover", "notif", "osd"].includes(win.mode); acceptedButtons: Qt.LeftButton; dragThreshold: 6
                          onActiveChanged: if (active) grip.start(); else grip.end(centroid.velocity); onActiveTranslationChanged: if (active) grip.move(activeTranslation) }
            HoverHandler { id: inHover }     // in here, not in `touch`: the buttons keep the pointer from anything that isn't around them
            QtObject { id: hover; readonly property bool hovered: inHover.hovered || gapHover.hovered || stripHover.hovered }

            // everything inside stays clear of the part past the edge
            Item {
                id: body
                x: win.upright && !win.east ? win.lift : 0
                y: win.bottom || win.upright ? 0 : win.lift + win.inset
                width: parent.width - (win.upright ? win.lift : 0)
                height: island.bodyHeight - win.inset

            // ===== compact / hover =====
            Item {
                id: compactView
                readonly property bool wide: win.mode === "hover"
                readonly property var acts: Apps.shownActivities
                readonly property bool listed: wide && (win.upright || acts.length > 0 || Shelf.files.length > 0 || (marks.active && marks.item?.any === true) || (songs.wanted && UpNext.next.length > 0))   // hovering opens the list of activities
                // with a notch, both sides are as wide as the wider one, so the gap stays in the middle
                readonly property real leftPart: gap.x
                readonly property real rightPart: compactRow.implicitWidth - gap.x - gap.width
                readonly property real bare: win.notch ? win.notchW + 2 * Math.max(leftPart, rightPart + spare) : compactRow.implicitWidth + spare
                // steady: as wide as it had to be, and only smaller again once nothing needed that room for half a minute
                readonly property bool steady: !win.wideBar && !win.upright && (Prefs.barWidth === "steady" || (Prefs.barWidth === "auto" && win.notch !== null))
                // and there's room for two small signs (silence, the mic, …) before they're there
                readonly property real spare: {
                    if (!steady) return 0;
                    const rest = [netSign, volSign, keySign, battSign, pctSign].reduce((n, c) => n + (c.visible ? c.implicitWidth + stateRow.spacing : 0), 0);
                    return Math.max(0, rest + 2 * 16 + stateRow.spacing - (stateRow.visible ? stateRow.implicitWidth : -compactRow.spacing));
                }
                readonly property string made: JSON.stringify([Prefs.pieces, Prefs.info, Prefs.barFont, Prefs.barSize, win.notchW, steady])
                property real held: 0
                property real most: 0
                function hold() { if (!steady || win.mode !== "compact") return; if (bare >= held) { held = bare; letGo.stop() } else if (letGo.running) most = Math.max(most, bare); else { most = bare; letGo.start() } }
                onBareChanged: if (!calm.running) calm.start()
                onMadeChanged: { letGo.stop(); held = 0; calm.restart() }
                Timer { id: calm; interval: 400; onTriggered: compactView.hold() }     // things come and go one after another, and after pointing at it the row needs a moment
                Connections { target: win; function onModeChanged() { calm.restart() } }
                Timer { id: letGo; interval: 30000; onTriggered: { compactView.held = compactView.most; compactView.hold() } }
                implicitWidth: win.upright ? win.bar + (listed ? 330 : 0) : win.sliver ? (win.sliverClock ? 74 : 96) : win.wideBar ? (listed ? 380 : 240) : Math.max(Math.max(bare, steady ? held : 0) + 28, listed ? 380 : 0)
                readonly property int head: win.wideBar ? 8 : win.bar          // over the list
                implicitHeight: win.upright ? Math.max(column.item?.implicitHeight ?? 0, listed ? actCol.implicitHeight + 28 : 0) : win.sliver ? (win.sliverClock ? 20 : 5) : listed ? head + actCol.implicitHeight + 12 : win.wideBar ? 1 : win.bar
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
                    onPressedChanged: grip.press(pressed && pressedButtons === Qt.LeftButton)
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
                GlideAll { row: compactRow; origin: win.notch ? gap.x + gap.width / 2 : win.wideBar ? 0 : compactRow.width / 2; time: Motion.grow }
                GlideAll { row: stateRow }
                component Stretch: Item { property bool stretches: true; property real room: 0; visible: win.wideBar && !win.built && !win.notch; implicitWidth: room; implicitHeight: 1 }

                RowLayout {
                    id: compactRow
                    parent: win.wideBar ? strip : compactView
                    visible: !win.upright; opacity: win.sliver ? 0 : 1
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

                    Workspaces { visible: !win.built && (Prefs.workspaces || compactView.wide) }
                    Stretch {}

                    // album art bubble while playing
                    Rectangle {
                        visible: Play.shown && Prefs.music && !win.built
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

                    BarText { visible: !win.built && Prefs.day && !compactView.wide && !Prefs.date; text: Qt.formatDateTime(clock.date, "ddd"); color: Theme.subtext }
                    BarText {
                        visible: !win.built
                        text: Theme.time(compactView.wide ? clock.date : Theme.told(clock.date), false, (Prefs.seconds && !LowPower.on))
                        font.pixelSize: Theme.barPx(14); font.weight: Font.Bold; color: rolling.active ? "transparent" : Theme.text
                        Loader { id: rolling; active: (Motion.on || Extras.on("rollnums")) && !(Prefs.seconds && !LowPower.on); sourceComponent: RollText { text: rolling.parent.text; font: rolling.parent.font } }
                    }
                    BarText {
                        visible: win.adds("date") && (compactView.wide || Prefs.date)
                        text: Qt.formatDateTime(clock.date, "ddd d MMM")
                        color: Theme.subtext; font.pixelSize: Theme.barPx(12)
                    }
                    BarText {
                        visible: win.adds("title") && compactView.wide && win.player !== null && (win.player?.trackTitle ?? "") !== ""
                        text: (win.player?.trackTitle ?? "") + (win.player?.trackArtist ? " · " + win.player.trackArtist : "")
                        Layout.maximumWidth: 240
                        color: Theme.subtext; font.pixelSize: Theme.barPx(12)
                    }

                    Stretch {}

                    // a bar built by hand, around the camera if there is one
                    Repeater { model: win.sides[0]; BarPiece { now: clock.date; live: win.seen; steady: compactView.steady; stretches: modelData === "gap" && win.wideBar && !win.notch } }
                    Item { id: gap; visible: win.notch !== null; implicitWidth: win.notchW; implicitHeight: 1 }
                    Repeater { model: win.sides[1]; BarPiece { now: clock.date; live: win.seen; steady: compactView.steady; stretches: modelData === "gap" && win.wideBar && !win.notch } }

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
                        visible: win.playing && Prefs.music && Prefs.original && !win.built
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
                    Icon { visible: Play.shown && !win.playing && Prefs.music && !win.built; name: "pause"; size: 14; color: Theme.accent }

                    // bars that follow the music
                    Wave { visible: win.playing && Prefs.music && !Prefs.original && !win.built; on: visible && compactView.visible && win.visible && !win.fullscreen && win.onFocused }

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
                        id: stateRow
                        spacing: 6
                        visible: (!win.full && !win.built) || (win.built && [netSign, volSign, battSign, pctSign].some(s => s.wanted)) || Sys.recording || Sys.micApps !== "" || Zen.on || Game.on || LowPower.on || Lumen.dnd || Notifs.hush !== "" || win.camera.length > 0 || win.watched.length > 0 || dots.count > 0 || (Prefs.layout && !win.built && Keyboard.code !== "")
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
                        Icon { visible: Zen.on; name: "spa"; size: 16; filled: true; color: "#5fb98a"; MouseArea { anchors { fill: parent; margins: -4 } cursorShape: Qt.PointingHandCursor; onClicked: Lumen.toggle("zen") } }
                        Icon { visible: LowPower.on; name: "energy_savings_leaf"; size: 16; color: Theme.green }
                        Icon { visible: Game.on; name: "sports_esports"; size: 16; color: Theme.subtext }
                        Icon { visible: Lumen.dnd; name: "notifications_off"; size: 16; color: Theme.subtext }
                        Icon { id: netSign; readonly property bool wanted: win.adds("wifi", "network") && (win.built || !win.full) && (Prefs.network || compactView.wide); visible: wanted; name: Sys.netIcon; size: 16; color: Theme.subtext }
                        Icon { id: volSign; readonly property bool wanted: win.adds("volume") && (win.built || !win.full) && compactView.wide; visible: wanted; name: Sys.volumeIcon; size: 16; color: Theme.subtext }
                        BarText { id: keySign; visible: !win.built && Prefs.layout && Keyboard.code !== ""; text: Keyboard.code; color: Theme.subtext }
                        Icon {
                            id: battSign; readonly property bool wanted: win.adds("battery") && Sys.hasBattery && Prefs.battery && (win.built || !win.full) && (Prefs.info !== "text" || compactView.wide || Sys.charging); visible: wanted
                            name: Sys.batteryIcon; size: 16
                            color: Sys.batteryPct <= Prefs.low && !Sys.charging ? Theme.red : Theme.subtext
                        }
                        BarText {
                            id: pctSign; readonly property bool wanted: win.adds("percent") && Sys.hasBattery && Prefs.battery && (win.built || !win.full) && (compactView.wide || Prefs.percent || Sys.batteryPct <= Math.max(20, Prefs.low)); visible: wanted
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

                // extra: standing up, everything is in a column of its own
                Loader { id: column; active: win.upright; x: win.east ? parent.width - width : 0; width: win.bar; height: parent.height; source: active ? "SideColumn.qml" : ""; onLoaded: { item.win = win; item.now = Qt.binding(() => clock.date) } }
                Loader { active: grip.pull > 0; y: win.bar; width: parent.width; height: grip.pull; sourceComponent: Component { Item {
                    opacity: Math.min(1, Math.max(0, (grip.pull - 26) / 50)); clip: true
                    Column { anchors.centerIn: parent; spacing: 4
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: grip.what.icon; size: 20; filled: grip.far; color: grip.far ? Theme.accent : Theme.subtext }
                        BarText { visible: grip.pull > 64; anchors.horizontalCenter: parent.horizontalCenter; text: grip.what.name; color: grip.far ? Theme.text : Theme.subtext } }
                } } }
                // extra: the sliver over a full screen
                Loader { active: win.sliver; anchors.fill: parent; sourceComponent: Component { Item {
                    BarText { visible: win.sliverClock; anchors.centerIn: parent; text: Theme.time(clock.date); font.weight: Font.Bold; font.pixelSize: 11 }
                    Rectangle { visible: !win.sliverClock || Sys.recording || win.camera.length > 0; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 24; height: 2; radius: 1; color: Sys.recording || win.camera.length ? Theme.red : Theme.alpha(Theme.text, 0.35) }
                } } }

                // hover: what every connected app is doing, with its buttons
                ScriptModel { id: actModel; objectProp: "app"; values: Motion.on && compactView.wide ? compactView.acts.slice(0, 4) : [] }
                GlideAll { row: actCol; down: true }
                ColumnLayout {
                    id: actCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: win.upright ? 14 : compactView.head + 2; leftMargin: win.upright && !win.east ? win.bar + 4 : 10; rightMargin: win.east ? win.bar + 4 : 10 }
                    spacing: 6
                    opacity: compactView.listed ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
                    // standing up there's no room on it for words: they're here
                    Loader { active: win.upright; visible: active; Layout.fillWidth: true; source: active ? "SideHead.qml" : ""; onLoaded: item.now = Qt.binding(() => clock.date) }
                    Loader { id: marks; active: Extras.on("marks"); visible: active && item?.any === true; Layout.fillWidth: true; source: active ? "SoonRow.qml" : "" }
                    ShelfRow { id: shelf; visible: Shelf.files.length > 0; Layout.fillWidth: true }
                    Loader { id: songs; readonly property bool wanted: compactView.wide && Extras.on("upnext") && Extras.opt("upnext", "hover") && Play.hum !== null; active: wanted && UpNext.next.length > 0; visible: active; Layout.fillWidth: true; sourceComponent: Component { UpNextList { most: 3 } } }
                    Repeater {
                        model: Motion.on ? actModel : compactView.wide ? compactView.acts.slice(0, 4) : []
                        ActivityCard { required property var modelData; act: Motion.on ? compactView.acts.find(a => a.app === modelData.app) ?? modelData : modelData; Layout.fillWidth: true }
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
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4; topMargin: 4 - 34 * notifView.drop }
                        scale: 1 - 0.05 * notifView.drop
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
                ScriptModel { id: fanModel; values: Motion.on && notifView.fanned ? notifView.list : [] }
                GlideAll { row: fanCol; down: true; unfolds: true }
                // a new one comes down over the one that was on top
                property var first: null
                property real drop: 0
                onListChanged: { const n = list[0] ?? null; if (Motion.on && n && first && n !== first && list.includes(first) && !fanned) dropIn.restart(); first = n }
                NumberAnimation { id: dropIn; target: notifView; property: "drop"; from: 1; to: 0; duration: Motion.move; easing.type: Easing.OutQuint }
                ColumnLayout {
                    id: fanCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 }
                    spacing: 4
                    opacity: notifView.fanned ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                    Repeater {
                        model: Motion.on ? fanModel : notifView.fanned ? notifView.list : []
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
            Loader {
                id: sizer
                readonly property bool busy: item?.busy ?? false
                active: win.sized; source: active ? "extras/PanelGrip.qml" : ""; z: 5
                anchors.right: parent.right; y: win.bottom ? 0 : parent.height - height
                onLoaded: item.win = win
            }
            PanelSlot { id: controlLoader; name: "control"; mode: win.mode; grow: win.grow; source: "ControlPanel.qml" }
            PanelSlot { id: launcherLoader; name: "launcher"; mode: win.mode; grow: win.grow; source: "LauncherPanel.qml" }
            PanelSlot { id: studioLoader; name: "studio"; mode: win.mode; grow: win.grow; source: "StudioPanel.qml" }
            PanelSlot { id: powerLoader; name: "power"; mode: win.mode; grow: win.grow; source: "PowerPanel.qml" }
            PanelSlot { id: overviewLoader; name: "overview"; mode: win.mode; grow: win.grow; source: "OverviewPanel.qml" }
            PanelSlot { id: newsLoader; name: "whatsnew"; mode: win.mode; grow: win.grow; source: "WhatsNewPanel.qml" }
            PanelSlot { id: scenesLoader; name: "scenes"; mode: win.mode; grow: win.grow; source: "ScenesPanel.qml" }
            PanelSlot { id: askLoader; name: "ask"; mode: win.mode; grow: win.grow; source: "AskPanel.qml" }
            PanelSlot { id: forumLoader; name: "forum"; mode: win.mode; grow: win.grow; source: "ForumPanel.qml" }
            PanelSlot { id: zenLoader; name: "zen"; mode: win.mode; grow: win.grow; source: "ZenPanel.qml" }
            PanelSlot { id: switchLoader; name: "switcher"; mode: win.mode; grow: win.grow; source: "SwitcherPanel.qml" }
            PanelSlot { id: arrangeLoader; name: "arrange"; mode: win.mode; grow: win.grow; source: "ArrangePanel.qml" }
            PanelSlot { id: passwordLoader; name: "password"; mode: win.mode; source: "PasswordPanel.qml" }
            PanelSlot { id: tourLoader; name: "welcome"; mode: win.mode; grow: win.grow; source: "WelcomePanel.qml" }
            }
        }

        // extra: what else is going on, in a dot next to the island, or the island splits in two
        SecondIsland { id: second; win: win; island: island; acts: compactView.acts }

        Turned {
        id: front
        // extra: the battery along the island's outline
        Loader {
            id: battline
            readonly property bool here: Extras.on("battline") && Sys.hasBattery && !win.wideBar && !win.pills
            active: here && !win.sliver; source: active ? "BatteryLine.qml" : ""
            x: flat.x; width: flat.width; height: flat.bodyHeight
            y: win.attached ? (win.bottom ? win.height - height + win.slide : -win.slide) : flat.y
            opacity: win.mode === "compact" || win.mode === "hover" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
            transform: Scale { origin.y: battline.height / 2; yScale: win.attached && win.bottom ? -1 : 1 }
            Binding { target: battline.item; property: "attached"; value: win.attached; when: battline.item !== null }
            Binding { target: battline.item; property: "corner"; value: island.radius; when: battline.item !== null }
            Binding { target: battline.item; property: "flare"; value: win.flare; when: battline.item !== null }
        }

        // extra: a mark for everything in the next hour
        Loader { active: Extras.on("marks") && Soon.list.length > 0 && !win.wideBar; anchors.fill: parent; source: active ? "SoonMarks.qml" : ""; onLoaded: { item.win = win; item.flat = flat } }
        // extra: how far a download or an installation is
        Loader { active: Loads.on; anchors.fill: parent; source: active ? "LoadLine.qml" : ""; onLoaded: { item.win = win; item.flat = flat } }

        Rectangle {
            x: flat.x; y: flat.y; width: flat.width; height: flat.height
            radius: island.radius; color: "transparent"
            border.width: singing_ ? 1.5 : 1; border.color: win.lineColor
            readonly property bool singing_: win.singing
            opacity: !win.attached && win.lined && win.bodied && !win.sliver ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
        }
        Shape {
            id: glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: win.attached && win.lined && win.bodied && !win.sliver ? 1 : 0
            visible: opacity > 0
            transform: [Translate { y: win.edge - win.slide }, Scale { origin.y: glow.height / 2; yScale: win.bottom ? -1 : 1 }]
            Behavior on opacity { NumberAnimation { duration: Theme.ms(400) } }
            readonly property real l: flat.x
            readonly property real r: flat.x + flat.width
            readonly property real b: flat.bodyHeight
            readonly property real f: win.flare
            readonly property real cr: Math.max(0.1, Math.min(island.radius, flat.bodyHeight - win.flare, flat.width / 2))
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

        // extras that dress the island up. Most of them know only the top and the bottom
        component Skin: Loader { required property string modelData; anchors.fill: parent; z: item?.below ? -1 : 0; Component.onCompleted: setSource("extras/" + modelData, { win: win, island: flat }) }
        Repeater { model: win.upright ? win.skins : []; Skin {} }
        }
        Repeater { model: win.upright ? [] : win.skins; Skin {} }
        }

        SystemClock { id: clock; precision: Prefs.seconds && !LowPower.on && !win.fullscreen && !Lumen.islandHidden ? SystemClock.Seconds : SystemClock.Minutes }
    }
}
