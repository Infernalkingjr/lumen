pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Hyprland
import "extras/ToolRules.js" as Rules
import "extras/Round3Rules.js" as Later

// The notification daemon. Popups show for a few seconds, history stays in the control centre.
Singleton {
    id: root
    property var popups: []
    // from the notification daemon, then from connected apps (see Apps), then the battery warning
    readonly property var history: server.trackedNotifications.values.concat(Apps.notifs, Battery.notes, Todo.notes, Extras.on("snooze") ? Hush.notes : [], own)
    readonly property bool important: popups.some(p => p.always)   // the island has to be seen now

    // a reply being typed into one of them (an extra). It stays, first, and new ones wait: nothing may slip under the words
    property var typing: null
    property string draft: ""
    function type(n) { draft = ""; typing = n }
    function send() { const n = typing, t = draft.trim(); typing = null; draft = ""; if (n && t && history.includes(n)) n.sendInlineReply(t) }
    Connections { target: Lumen; function onPanelChanged() { root.typing = null } }

    function dismissPopup(n) { if (typing === n) typing = null; popups = popups.filter(p => p !== n); if (held.includes(n)) held = held.filter(p => p !== n) }

    // Each popup leaves on its own timer; hovering the island holds them all.
    property bool paused: false
    property var expiry: ({})
    Timer {
        interval: 250; repeat: true
        running: root.popups.some(p => !p.sticky)
        onTriggered: {
            const now = Date.now();
            if (root.paused || root.typing) {
                for (const k in root.expiry) root.expiry[k] += interval;
                return;
            }
            // nobody sees it behind a panel or the lock screen, so an important one waits
            if (Lumen.panel !== "" || Sys.locked) for (const p of root.popups) if (p.always) root.expiry[p.id] += interval;
            const keep = root.popups.filter(p => (root.expiry[p.id] ?? 0) > now);
            if (keep.length !== root.popups.length) root.popups = keep;
        }
    }
    readonly property var newest: popups[0] ?? (history.length ? history[history.length - 1] : null)
    // the extra "A click opens the chat": the app does it, and if its window is somewhere else we go there
    function follow(n, action) {
        const id = String(n.desktopEntry || n.appName || "").toLowerCase(); action.invoke(); dismissPopup(n); Lumen.close();
        const t = id ? Hyprland.toplevels.values.find(t => Hidden.app(t).toLowerCase() === id || Hidden.entry(t)?.id.toLowerCase() === id || Hidden.entry(t)?.name.toLowerCase() === id) : null; if (t) Hidden.go(t);
    }
    // Super+comma: run the newest notification's first action, or just dismiss it
    function act() {
        const n = newest;
        if (!n) return;
        if (n.open) n.open();   // a reminder: its first button would tick the task
        else if (n.actions && n.actions.length > 0) n.actions[0].invoke();
        else n.dismiss();
    }
    function dismissNewest() { if (newest) newest.dismiss() }
    // the extra "Cards fall down": first they do, then they're gone
    property bool falling: false
    Timer { id: fall; interval: 620; onTriggered: { root.clearAll(); root.falling = false } }
    function clearAll() {
        if (Extras.on("cardfall") && !falling && Theme.ms(100) > 0 && Lumen.panel === "control") { falling = true; fall.restart(); return }
        for (const n of history.slice()) n.dismiss();
        popups = [];
    }

    // Game mode, the focus timer, and the extras for it (quiet hours, class, sharing): they wait, and come up together when it ends.
    readonly property string hush: ["quiethours", "quietclass", "quietshare"].some(e => Extras.on(e)) ? Hush.why : ""
    // the extra "Quiet in games": also when a game fills the screen, and one card after it instead of all of them
    readonly property var inFront: Extras.on("gamequiet") && (Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false) ? Hyprland.activeToplevel : null
    readonly property bool gaming: Extras.on("gamequiet") && (Game.on || inFront !== null && Later.isGame(Hidden.app(inFront), Hidden.entry(inFront)?.categories))
    property bool played: false
    onGamingChanged: if (gaming) played = true
    readonly property bool quiet: Game.on || gaming || Zen.quiet || Focus.quiet || hush !== "" || typing !== null
    onQuietChanged: {
        if (quiet) return;
        const list = held, after = played; held = []; played = false;
        if (after && Extras.on("gamequiet") && list.length > 1) { note({ key: "gamequiet", icon: "sports_esports", title: list.length + " while you played", text: Later.summary(list.map(n => n.appName)), seconds: 12 }); return }
        for (const n of list.slice(-5)) if (history.includes(n)) pop(n);
    }
    property var held: []

    signal arrived(var n)            // an app sent one
    signal noted(var n)              // Lumen itself said something
    signal popping(var n)            // it's about to be shown, if nothing holds it back
    signal shown(var n)              // and now it is
    // show it in the island for a few seconds
    function pop(n) {
        popping(n);
        const through = n.always || n.urgency === NotificationUrgency.Critical || Extras.on("vip") && Hush.vip(n);
        if (!through && Extras.on("mutetoday") && Hush.muted(n.appName)) return;
        if (!through && Extras.on("mentions") && Rules.chatter(n.appName, n.summary, n.body, Extras.opt("mentions", "apps"), Extras.opt("mentions", "names"), Extras.opt("mentions", "all"))) return;       // it's in the control centre
        if (!n.always && typing !== null && !Lumen.dnd || !through && quiet && !Lumen.dnd) { held = [...held, n].slice(-20); return }
        if (!through && Lumen.dnd) return;
        expiry[n.id] = n.sticky ? Infinity : Date.now() + (n.expireTimeout > 0 ? Math.min(n.expireTimeout, n.plain ? 30000 : Math.max(8000, Prefs.popup * 1000)) : Prefs.popup * 1000);
        const all = [n, ...popups];
        popups = [...all.filter(p => p === typing), ...all.filter(p => p.sticky && p !== typing), ...all.filter(p => !p.sticky && p !== typing)].slice(0, 5);
        shown(n);
    }

    // one of Lumen's own: { app, icon, title, text, key, actions: [{ label, run }] }. The same key takes the place of the one before
    property var own: []
    property int count: 0
    function note(d) {
        for (const o of own.filter(o => d.key && o.key === d.key)) o.dismiss();
        const n = noteC.createObject(root, { key: d.key ?? "", id: "own:" + (++count), appName: d.app ?? "Lumen", summary: d.title, body: d.text ?? "", symbol: d.icon ?? "", image: d.image ?? "", expireTimeout: (d.seconds ?? 0) * 1000 });
        n.actions = (d.actions ?? []).map(a => ({ text: a.label, invoke: () => { n.dismiss(); a.run() } }));
        own = [...own, n].slice(-30); if (!d.asks) noted(n); pop(n); return n;
    }
    Component {
        id: noteC
        QtObject {
            id: note
            property string key
            property string id
            property string appName
            property string summary
            property string body
            property string symbol
            property string image
            property var actions: []
            property real expireTimeout
            readonly property string appIcon: ""
            readonly property bool plain: true
            readonly property int urgency: NotificationUrgency.Normal
            function dismiss() { if (!root.own.includes(note)) return; root.own = root.own.filter(n => n !== note); root.dismissPopup(note); note.destroy(1000) }
        }
    }

    // ---------- the extra "Progress stays in one place" ----------
    // 0 to 1, or -1 when it isn't about progress
    function progress(n) { const v = Extras.on("oneprogress") ? n?.hints?.value : undefined; return typeof v === "number" && v >= 0 ? Math.min(1, v / 100) : -1 }
    function same(n) { const h = n.hints ?? {}, t = h["x-canonical-private-synchronous"] || h["x-dunst-stack-tag"]; return t ? n.appName + "|" + t : typeof h.value === "number" ? n.appName + "||" + Rules.bare(n.summary) : "" }
    // the new one goes where the old one is. true: it's settled, and doesn't pop up again
    function inPlace(n) {
        const k = same(n), old = k ? server.trackedNotifications.values.filter(o => o !== n && same(o) === k) : []; if (!old.length) return false;
        const up = old.find(o => popups.includes(o)), going = progress(n) >= 0 && progress(n) < 1;
        if (up) { expiry[n.id] = Date.now() + Prefs.popup * 1000; popups = popups.map(p => p === up ? n : p) }
        for (const o of old) o.dismiss();
        return !!up || going;
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        inlineReplySupported: Extras.on("reply")
        imageSupported: true
        bodyMarkupSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            root.arrived(n);
            if (!Extras.on("oneprogress") || !root.inPlace(n)) root.pop(n);
            n.closed.connect(() => root.dismissPopup(n));
        }
    }
}
