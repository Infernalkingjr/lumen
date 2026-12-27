pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Popups show for a few seconds, history stays in the control centre.
Singleton {
    id: root
    property var popups: []
    // from the notification daemon, then from connected apps (see Apps), then the battery warning
    readonly property var history: server.trackedNotifications.values.concat(Apps.notifs, Battery.notes, Todo.notes)
    readonly property bool important: popups.some(p => p.always)   // the island has to be seen now

    function dismissPopup(n) { popups = popups.filter(p => p !== n); if (held.includes(n)) held = held.filter(p => p !== n) }

    // Each popup leaves on its own timer; hovering the island holds them all.
    property bool paused: false
    property var expiry: ({})
    Timer {
        interval: 250; repeat: true
        running: root.popups.some(p => !p.sticky)
        onTriggered: {
            const now = Date.now();
            if (root.paused) {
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

    // Game mode: they wait, and come up together when it ends.
    property var held: []
    Connections {
        target: Game
        function onOnChanged() {
            if (Game.on) return;
            const list = root.held; root.held = [];
            for (const n of list.slice(-5)) if (root.history.includes(n)) root.pop(n);
        }
    }

    // show it in the island for a few seconds
    function pop(n) {
        if (!n.always && Game.on && !Lumen.dnd && n.urgency !== NotificationUrgency.Critical) { held = [...held, n].slice(-20); return }
        if (!n.always && Lumen.dnd && n.urgency !== NotificationUrgency.Critical) return;
        expiry[n.id] = n.sticky ? Infinity : Date.now() + (n.expireTimeout > 0 ? Math.min(n.expireTimeout, n.plain ? 30000 : Math.max(8000, Prefs.popup * 1000)) : Prefs.popup * 1000);
        const all = [n, ...popups];
        popups = [...all.filter(p => p.sticky), ...all.filter(p => !p.sticky)].slice(0, 5);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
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
