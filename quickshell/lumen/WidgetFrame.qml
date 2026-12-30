import QtQuick

// One widget on the desktop: its card, its place, and dragging.
Rectangle {
    id: f
    property string wid
    property Item area
    signal typing(bool on)
    readonly property bool dragging: drag.active
    readonly property Item inside: loader.item
    readonly property string app: wid.startsWith("app:") ? wid.slice(4) : ""
    readonly property var ex: app ? null : Extras.widgets.find(e => e.id === wid) ?? null     // an extra
    readonly property bool bare: ex?.bare === true || (typeof ex?.bare === "string" && !Extras.opt(wid, ex.bare))     // it brings its own, or has an option for a card
    readonly property string look: app || ex ? "card" : Desktop.look(wid)
    readonly property bool own: look !== "card"    // the look decides the size
    readonly property bool card: look !== "bare" && !bare && !(wid === "clock" && !own)   // has a background
    readonly property real blurRadius: radius
    signal menu(real x, real y)

    // where widgets go until they're dragged: a left and a right column
    readonly property var start: ({ clock: [48, 72], calendar: [48, 264], todo: [48, 504], music: [-48, 72], stats: [-48, 200], weather: [-48, 360], month: [-48, 560],
                                     news: [440, 72], mail: [440, 408], phone: [440, 744], birthdays: [800, 72], photo: [800, 408], shortcuts: [800, 744], smp: [1160, 72], calls: [1160, 408] })
    readonly property var saved: Desktop.places[wid] ?? ({})
    readonly property var home: {
        if (saved.x !== undefined) return [saved.x, saved.y];
        let s = start[wid];
        if (!s && ex) s = [Math.round((area.width - 320) / 2), 120];      // DesktopWidgets finds it a free spot
        if (!s) {   // app widgets fill the middle column, top to bottom
            const n = Desktop.all.filter(w => w.app && Desktop.isOn(w.id)).findIndex(w => w.id === wid);
            s = [Math.round((area.width - 320) / 2) + Math.floor(n / 4) * 336, 120 + (n % 4) * 200];
        }
        return [s[0] < 0 ? area.width - width + s[0] : s[0], s[1]];
    }
    function clampX(v) { return Math.max(8, Math.min(area.width - width - 8, v)) }
    function clampY(v) { return Math.max(44, Math.min(area.height - height - 8, v)) }
    x: clampX(home[0])
    y: clampY(home[1])

    readonly property bool padded: card && !own
    width: padded ? 320 : loader.item?.implicitWidth ?? 0
    height: loader.item ? loader.item.implicitHeight + (padded ? 32 : 0) : 0
    radius: Theme.style ? Theme.r(24) : ({ card: 24, bare: 8, glass: 22, tile: 28, board: 16 })[look]
    color: !card ? "transparent" : Theme.style ? Theme.surface : ({ card: Theme.alpha(Theme.bg, 0.72), glass: Theme.alpha(Theme.mix(Theme.bg, Theme.text, Theme.dark ? 0.12 : 0), 0.56),
                                      tile: Theme.alpha(Theme.mix(Theme.bg, Theme.surface2, 0.5), 0.96), board: Theme.surface })[look]
    border.width: Theme.style && !drag.active ? 0 : (card && look !== "board") || drag.active ? 1 : 0
    border.color: drag.active ? Theme.accent : Theme.alpha(Theme.text, look === "glass" ? 0.24 : 0.08)

    rotation: card && Theme.wears.tilt && !drag.active ? Theme.wears.tilt * [-1, 0.7, -0.4, 1][(wid.length + wid.charCodeAt(0)) % 4] : 0
    antialiasing: rotation !== 0
    Dress { kind: "card"; visible: f.card; fill: f.color }
    // extra: near another widget it goes in line with it, or next to it with the same gap as everywhere
    property var others: []
    property var held: [0, 0]        // in line with something, sideways and up and down
    signal guides(var lines)         // [{ x, y, w, h }]
    function stick(px, py) {
        if (!Extras.on("snap")) return [px, py];
        const near = 12, gap = 16, best = [[near, px], [near, py]], lines = [null, null];
        const pull = (k, at, to, line) => { const d = Math.abs(at - to); if (d < best[k][0]) { best[k] = [d, to]; lines[k] = line } };
        for (const o of others) {
            if (o === f || !o.width) continue;
            const r = o.x + o.width, b = o.y + o.height, top = Math.min(o.y, py), left = Math.min(o.x, px), tall = Math.max(b, py + height) - top, wide = Math.max(r, px + width) - left;
            const beside = py < b + gap && o.y < py + height + gap, over = px < r + gap && o.x < px + width + gap;
            pull(0, px, o.x, { x: o.x, y: top, w: 1, h: tall }); pull(0, px, r - width, { x: r, y: top, w: 1, h: tall });
            if (beside) { pull(0, px, r + gap, { x: r + gap / 2, y: top, w: 1, h: tall }); pull(0, px, o.x - gap - width, { x: o.x - gap / 2, y: top, w: 1, h: tall }) }
            pull(1, py, o.y, { x: left, y: o.y, w: wide, h: 1 }); pull(1, py, b - height, { x: left, y: b, w: wide, h: 1 });
            if (over) { pull(1, py, b + gap, { x: left, y: b + gap / 2, w: wide, h: 1 }); pull(1, py, o.y - gap - height, { x: left, y: o.y - gap / 2, w: wide, h: 1 }) }
        }
        held = lines.map(l => l ? 1 : 0); guides(lines.filter(l => l));
        return [best[0][1], best[1][1]];
    }

    TapHandler { acceptedButtons: Qt.RightButton; onTapped: e => { const p = f.mapToItem(f.area, e.position.x, e.position.y); f.menu(p.x, p.y) } }
    DragHandler {
        id: drag
        cursorShape: Qt.ClosedHandCursor
        property point from
        onActiveChanged: {
            if (active) { from = Qt.point(f.x, f.y); f.z = 1; return }
            // let go: snap to an 8 px grid, remember, and follow the saved place again
            Desktop.place(f.wid, f.clampX(f.held[0] ? f.x : Math.round(f.x / 8) * 8), f.clampY(f.held[1] ? f.y : Math.round(f.y / 8) * 8));
            f.held = [0, 0]; f.guides([]);
            f.z = 0;
            f.x = Qt.binding(() => f.clampX(f.home[0]));
            f.y = Qt.binding(() => f.clampY(f.home[1]));
        }
        target: null
        onTranslationChanged: if (active) { const at = f.stick(from.x + activeTranslation.x, from.y + activeTranslation.y); f.x = f.clampX(at[0]); f.y = f.clampY(at[1]) }
    }

    Loader {
        id: loader
        x: f.padded ? 16 : 0; y: x
        width: f.padded ? f.width - 32 : implicitWidth
        source: Desktop.file(f.wid, f.look)
        Binding { target: loader.item; when: f.app !== "" && loader.item !== null; property: "app"; value: f.app }
        Binding { target: loader.item; when: !f.app && loader.item?.wid !== undefined; property: "wid"; value: f.wid }
        Connections { target: loader.item; ignoreUnknownSignals: true; function onTyping(on) { f.typing(on) } }
    }
}
