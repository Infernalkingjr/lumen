import QtQuick

// One widget on the desktop: its card, its place, and dragging.
Rectangle {
    id: f
    property string wid
    property Item area
    signal typing(bool on)
    readonly property bool dragging: drag.active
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
    radius: ({ card: 24, bare: 8, glass: 22, tile: 28, board: 16 })[look]
    color: !card ? "transparent" : ({ card: Theme.alpha(Theme.bg, 0.72), glass: Theme.alpha(Theme.mix(Theme.bg, Theme.text, Theme.dark ? 0.12 : 0), 0.56),
                                      tile: Theme.alpha(Theme.mix(Theme.bg, Theme.surface2, 0.5), 0.96), board: Theme.surface })[look]
    border.width: (card && look !== "board") || drag.active ? 1 : 0
    border.color: drag.active ? Theme.accent : Theme.alpha(Theme.text, look === "glass" ? 0.24 : 0.08)

    TapHandler { acceptedButtons: Qt.RightButton; onTapped: e => { const p = f.mapToItem(f.area, e.position.x, e.position.y); f.menu(p.x, p.y) } }
    DragHandler {
        id: drag
        cursorShape: Qt.ClosedHandCursor
        property point from
        onActiveChanged: {
            if (active) { from = Qt.point(f.x, f.y); f.z = 1; return }
            // let go: snap to an 8 px grid, remember, and follow the saved place again
            Desktop.place(f.wid, f.clampX(Math.round(f.x / 8) * 8), f.clampY(Math.round(f.y / 8) * 8));
            f.z = 0;
            f.x = Qt.binding(() => f.clampX(f.home[0]));
            f.y = Qt.binding(() => f.clampY(f.home[1]));
        }
        target: null
        onTranslationChanged: if (active) { f.x = f.clampX(from.x + activeTranslation.x); f.y = f.clampY(from.y + activeTranslation.y) }
    }

    Loader {
        id: loader
        x: f.padded ? 16 : 0; y: x
        width: f.padded ? f.width - 32 : implicitWidth
        source: f.ex ? "extras/" + f.ex.file : f.own ? "Look" + f.look[0].toUpperCase() + f.look.slice(1) + ".qml" : f.app ? "AppWidget.qml" : ({ clock: "ClockWidget.qml", calendar: "CalendarWidget.qml", todo: "TodoWidget.qml",
                                             music: "MusicWidget.qml", stats: "StatsWidget.qml", weather: "WeatherWidget.qml", month: "MonthWidget.qml" })[f.wid] ?? "LookCard.qml"
        Binding { target: loader.item; when: f.app !== "" && loader.item !== null; property: "app"; value: f.app }
        Binding { target: loader.item; when: !f.app && loader.item?.wid !== undefined; property: "wid"; value: f.wid }
        Connections { target: loader.item; ignoreUnknownSignals: true; function onTyping(on) { f.typing(on) } }
    }
}
