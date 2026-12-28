pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// New versions of Lumen, through `lumen-update`. It looks once a day and installs only when asked.
Singleton {
    id: root
    readonly property string tool: Lumen.home + "/.local/bin/lumen-update"
    property string version: ""      // what's running
    property string latest: ""
    property var notes: []
    property bool available: false
    property bool local: false       // from a folder on this computer instead of GitHub
    property string problem: ""
    property bool checked: false
    property real at: 0
    readonly property bool checking: look.running
    property bool installing: false
    property string mine: ""         // the version these files are, and what came with it
    property var myNotes: []
    property bool loginAble: false   // the login screen: can it be here, is it, is there a newer one
    property bool loginHere: false
    property bool loginNew: false
    property bool loginBusy: false

    function askLogin() { if (!loginLook.running) loginLook.running = true }
    function installLogin() { if (loginBusy) return; loginBusy = true; problem = ""; loginRun.running = true }

    // apps that come with Lumen: does this one have it, is it here, is there a newer one
    readonly property var extras: [
        { id: "pigeon", name: "Pigeon", icon: "mail", about: "Gmail, calendar, to-do and news in one window" },
        { id: "hum", name: "hum", icon: "music_note", about: "A music player with lyrics, playlists and mixes" }
    ].map(x => Object.assign({ able: false, here: false, fresh: false }, more[x.id] ?? {}, x)).filter(x => x.able)
    property var more: ({})
    property string moreBusy: ""
    function askMore() { Desktop.lookForPigeon(); if (!moreLook.running) moreLook.running = true }
    function getMore(id) { if (moreBusy) return; moreBusy = id; moreRun.command = [moreTool, "install", id]; moreRun.running = true }
    readonly property string moreTool: Lumen.home + "/.local/bin/lumen-more"

    function check() { if (!look.running && !installing) look.running = true }
    // Lumen is restarted by it, so it runs on its own. If it fails before that, Lumen is still here to say so.
    function install() {
        if (installing || !available) return;
        installing = true; problem = "";
        Quickshell.execDetached([tool, "install", "--quiet"]);
    }

    Process {
        id: look
        command: [root.tool, "check"]
        stdout: StdioCollector { id: out }
        onExited: {
            root.checked = true; root.at = Date.now();
            try {
                const j = JSON.parse(out.text);
                root.version = String(j.version ?? "");
                root.latest = String(j.latest ?? "");
                root.notes = Array.isArray(j.notes) ? j.notes.map(n => String(n).slice(0, 200)).slice(0, 12) : [];
                root.available = j.available === true;
                root.local = j.local === true;
                root.problem = String(j.problem ?? "");
            } catch (e) { root.problem = "The updater didn't answer" }
        }
    }
    Process {
        id: loginLook
        command: [root.tool, "login-status"]
        stdout: StdioCollector { id: loginOut }
        onExited: {
            try {
                const j = JSON.parse(loginOut.text);
                root.loginAble = j.able === true; root.loginHere = j.installed === true; root.loginNew = j.update === true;
            } catch (e) {}
        }
    }
    // runs until its terminal is closed
    Process {
        id: loginRun
        command: [root.tool, "login"]
        stderr: StdioCollector { id: loginErr }
        onStarted: Lumen.close()
        onExited: code => {
            root.loginBusy = false; root.askLogin();
            const why = loginErr.text.trim().split("\n").find(l => l.startsWith("Stopped: "));
            if (code !== 0 && why) { root.problem = why.slice(9); Quickshell.execDetached(["notify-send", "-a", "Lumen", "The login screen is the same as before", root.problem]) }
        }
    }
    Process {
        id: moreLook
        command: [root.moreTool, "status"]
        stdout: StdioCollector { id: moreOut }
        onExited: { try { root.more = JSON.parse(moreOut.text) } catch (e) {} }
    }
    // runs until its terminal is closed, and says there what went wrong
    Process {
        id: moreRun
        onStarted: Lumen.close()
        onExited: { root.moreBusy = ""; root.askMore() }
    }
    // after an update the apps that come with Lumen are put in by themselves. It says which one it's at
    Process {
        id: moreAuto
        command: [root.moreTool, "auto"]
        stdout: SplitParser { onRead: l => { if (l.startsWith("busy ")) root.moreBusy = l.slice(5) } }
        onExited: { root.moreBusy = ""; root.askMore() }
    }
    FileView {
        path: Quickshell.shellPath("version.json")
        printErrors: false               // the project folder has none
        onLoaded: { try { const j = JSON.parse(text()); root.mine = String(j.version ?? ""); root.myNotes = Array.isArray(j.notes) ? j.notes.map(n => String(n).slice(0, 200)).slice(0, 12) : [] } catch (e) {} }
    }
    // left by the installer after an update: show what's new, once, when nothing is in the way
    FileView {
        id: fresh
        path: Lumen.home + "/.cache/lumen/whats-new"
        printErrors: false
        onLoaded: if (!root.show) root.show = "whatsnew"
    }
    // left by the installer the first time: the tour
    FileView {
        path: Lumen.home + "/.cache/lumen/welcome"
        printErrors: false
        onLoaded: root.show = "welcome"
    }
    property string show: ""
    Timer {
        interval: 2500; repeat: true
        running: root.show !== "" && (root.show === "welcome" || root.mine !== "")
        onTriggered: {
            if (Lumen.panel !== "" || Game.on || Sys.locked) return;
            const p = root.show; root.show = "";
            Quickshell.execDetached(["rm", "-f", Lumen.home + "/.cache/lumen/whats-new", Lumen.home + "/.cache/lumen/welcome"]);
            Lumen.panel = p;
            if (p === "whatsnew" && !root.moreBusy) moreAuto.running = true;
        }
    }
    FileView {
        path: Lumen.home + "/.cache/lumen/update-failed"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { if (root.installing && text().trim()) { root.problem = text().trim(); root.installing = false } }
    }
    Timer { interval: 20000; running: Prefs.checkUpdates && !root.checked; onTriggered: root.check() }
    // by the clock and not by the interval, so a laptop that sleeps a lot still looks every day
    Timer { interval: 1800000; repeat: true; running: Prefs.checkUpdates; onTriggered: if (Date.now() - root.at > 86400000) root.check() }
}
