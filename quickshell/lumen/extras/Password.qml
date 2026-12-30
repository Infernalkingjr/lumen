import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../PromptRules.js" as Rules

// Shows polkit's questions on the island. Only one program in a session can: with another one there this waits, and looks again now and then.
// Never at a locked screen: a finger meant for the lock could say yes to something else. What asks then is turned down, and you hear of it later
Scope {
    id: root
    property var flows: []           // the newest is last and is shown first, see below
    readonly property var agent: side.item
    property int missed: 0

    // in a hidden desktop only tests/polkit will do, and nothing if that isn't there: a real one in there would be the real desktop's
    LazyLoader { id: side; active: true; source: Quickshell.env("LUMEN_SANDBOX") ? Qt.resolvedUrl("polkit/PolkitAgent.qml") : Qt.resolvedUrl("PolkitSide.qml") }
    property int looks: 0
    Timer { interval: root.looks < 5 ? 4000 : 300000; repeat: true; running: !root.agent?.isRegistered; onTriggered: { root.looks++; Prompt.aside = true; side.active = false; side.active = true } }
    Connections { target: root.agent; function onIsRegisteredChanged() { root.know() } function onAuthenticationRequestStarted() { root.come(root.agent.flow) } }
    onAgentChanged: know()
    function know() { if (agent?.isRegistered) { looks = 0; Prompt.aside = false } }

    // Quickshell puts a second request in the first one's place without ending the first, and throws the second away if the first ends before it.
    // So the newest is always answered first, and the older ones are kept here until it's their turn
    function come(flow) {
        if (!flow || flows.includes(flow)) return;
        flow.isCompletedChanged.connect(() => root.leave(flow)); flows = [...flows, flow];
        const mine = Array.from(flow.identities ?? []).find(i => !i.isGroup && i.string === Quickshell.env("USER"));
        if (mine && !Rules.same(flow.selectedIdentity, mine)) flow.selectedIdentity = mine;
        if (Sys.locked) { turnDown(); return }
        show(); check();
    }
    function leave(flow) { flows = flows.filter(f => f !== flow && there(f)); show() }
    property bool open: false        // Hyprland said that the screen isn't locked. It's asked again twice a second
    function there(f) { try { return f.isCompleted === false } catch (e) { return false } }      // Quickshell can take one away
    function show() {
        const f = open ? flows[flows.length - 1] ?? null : null;
        Prompt.more = Math.max(0, flows.length - 1);
        if (Prompt.flow === f) return;
        if (f && !Prompt.on) { Prompt.screen = Lumen.focusedScreen()?.name ?? ""; Lumen.close() }
        Prompt.flow = f; if (f) late.restart(); else { late.stop(); open = false }
    }
    // newest first here as well
    function drop() { for (const f of flows.filter(there).reverse()) f.cancelAuthenticationRequest(); flows = []; show() }
    function turnDown() { missed += flows.length; drop(); tell.restart() }
    Connections {
        target: Prompt
        function onTyped() { late.restart() }
        function onDropped() { root.flows[root.flows.length - 1]?.cancelAuthenticationRequest() }
    }
    Timer { id: late; interval: Prompt.wait; onTriggered: root.flows[root.flows.length - 1]?.cancelAuthenticationRequest() }
    // nothing takes its place while it's there: what's typed would end up in that
    Connections { target: Lumen; function onPanelChanged() { if (Prompt.on && Lumen.panel) Lumen.close() } }
    Connections { target: Quickshell; function onScreensChanged() { if (Prompt.on && !Quickshell.screens.some(s => s.name === Prompt.screen)) Prompt.screen = Lumen.focusedScreen()?.name ?? "" } }

    Open { id: open_ }
    function check() { if (flows.length) open_.when(() => { root.open = root.flows.length > 0; root.show() }, () => root.turnDown()) }
    Timer { interval: 500; repeat: true; running: root.flows.length > 0; onTriggered: { if (root.flows.some(f => !root.there(f))) root.leave(null); root.check() } }
    Connections { target: Sys; function onLockedChanged() { if (Sys.locked) { if (root.flows.length) root.turnDown() } else if (root.missed) tell.restart() } }
    Timer { id: tell; interval: 3000; onTriggered: if (!Sys.locked && root.missed) { Notifs.note({ key: "password", icon: "lock", title: root.missed === 1 ? "Something wanted your password" : root.missed + " times something wanted your password", text: "The screen was locked, so the answer was no", seconds: 12 }); root.missed = 0 } }

    Component.onDestruction: { drop(); Prompt.flow = null; Prompt.aside = false }
}
