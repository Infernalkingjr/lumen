pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Popups show for a few seconds, history stays in the control centre.
Singleton {
    id: root
    property var popups: []
    // from the notification daemon, then from connected apps (see Apps), then the battery warning
    readonly property var history: server.trackedNotifications.values.concat(Apps.notifs, Battery.notes, Todo.notes, Extras.on("snooze") ? Hush.notes : [])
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
    // Super+comma: run the newest notification's first action, or just dismiss it
    function act() {
        const n = newest;
        if (!n) return;
        if (n.open) n.open();   // a reminder: its first button would tick the task
        else if (n.actions && n.actions.length > 0) n.actions[0].invoke();
        else n.dismiss();
    }
    function dismissNewest() { if (newest) newest.dismiss() }
    function clearAll() {
        for (const n of history.slice()) n.dismiss();
        popups = [];
    }

    // Game mode, the focus timer, and the extras for it (quiet hours, class, sharing): they wait, and come up together when it ends.
    readonly property string hush: ["quiethours", "quietclass", "quietshare"].some(e => Extras.on(e)) ? Hush.why : ""
    readonly property bool quiet: Game.on || Focus.quiet || hush !== "" || typing !== null
    onQuietChanged: {
        if (quiet) return;
        const list = held; held = [];
        for (const n of list.slice(-5)) if (history.includes(n)) pop(n);
    }
    property var held: []

    // show it in the island for a few seconds
    function pop(n) {
        const through = n.always || n.urgency === NotificationUrgency.Critical || Extras.on("vip") && Hush.vip(n);
        if (!through && Extras.on("mutetoday") && Hush.muted(n.appName)) return;
        if (!n.always && typing !== null && !Lumen.dnd || !through && quiet && !Lumen.dnd) { held = [...held, n].slice(-20); return }
        if (!through && Lumen.dnd) return;
        expiry[n.id] = n.sticky ? Infinity : Date.now() + (n.expireTimeout > 0 ? Math.min(n.expireTimeout, n.plain ? 30000 : Math.max(8000, Prefs.popup * 1000)) : Prefs.popup * 1000);
        const all = [n, ...popups];
        popups = [...all.filter(p => p === typing), ...all.filter(p => p.sticky && p !== typing), ...all.filter(p => !p.sticky && p !== typing)].slice(0, 5);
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
            root.pop(n);
            n.closed.connect(() => root.dismissPopup(n));
        }
    }
}
