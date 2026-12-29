pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// System status: audio, battery, Wi-Fi, Bluetooth, brightness, idle.
Singleton {
    id: root

    // audio
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    function setVolume(v) { if (sink?.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)) } }
    function toggleMute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted }
    readonly property string volumeIcon: muted || volume === 0 ? "volume_off" : volume < 0.34 ? "volume_mute"
                                         : volume < 0.67 ? "volume_down" : "volume_up"
    PwObjectTracker { objects: [root.sink, root.source].filter(o => o) }

    // microphone
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool hasMic: !!source?.audio
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    function setMicVolume(v) { if (source?.audio) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1, v)) } }
    function toggleMicMute() { if (source?.audio) source.audio.muted = !source.audio.muted }
    readonly property string micIcon: micMuted || micVolume === 0 ? "mic_off" : "mic"
    // apps recording from a real microphone right now (not from a speaker monitor)
    readonly property var micUsers: Pipewire.linkGroups.values
        .filter(l => l.source?.audio && !l.source.isStream && !l.source.isSink && l.target?.isStream).map(l => l.target)
    PwObjectTracker { objects: root.micUsers }
    readonly property string micApps: [...new Set(micUsers.map(n => n.properties["application.name"]
        || n.properties["application.process.binary"] || "An app"))].sort().join(", ")

    // battery
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property int batteryPct: Math.round((battery?.percentage ?? 0) * 100)
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
    readonly property string batteryIcon: charging ? "battery_charging_full"
        : batteryPct > 90 ? "battery_full" : batteryPct > 75 ? "battery_6_bar" : batteryPct > 60 ? "battery_5_bar"
        : batteryPct > 45 ? "battery_4_bar" : batteryPct > 30 ? "battery_3_bar" : batteryPct > 15 ? "battery_2_bar" : "battery_alert"

    // wifi / network (nmcli)
    property bool wifiOn: true
    property string netType: ""      // wifi | ethernet | ""
    property string ssid: ""
    property int signal: 0
    readonly property string netIcon: netType === "ethernet" ? "lan" : !wifiOn ? "wifi_off" : netType !== "wifi" ? "signal_wifi_bad"
        : signal > 70 ? "wifi" : signal > 40 ? "wifi_2_bar" : "wifi_1_bar"
    function setWifi(on) { wifiOn = on; Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"]); netTimer.restart() }

    // bluetooth
    property bool btOn: false
    function setBt(on) { btOn = on; Quickshell.execDetached(["bluetoothctl", "power", on ? "on" : "off"]) }

    // brightness
    property real brightness: 1
    property bool hasBrightness: false
    function setBrightness(v) {
        brightness = Math.max(0.01, Math.min(1, v));
        Quickshell.execDetached(["brightnessctl", "-q", "set", Math.round(brightness * 100) + "%"]);
    }
    function readBrightness() { brightProc.running = true }

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/lumen-do"

    // Staying awake asks the compositor not to count this session as idle (the inhibitor is
    // in Background.qml). hypridle keeps running, so if the shell stops or crashes the
    // screen locks as usual. It's also "awake" when no hypridle runs: nothing would lock.
    property bool stayAwake: false
    property bool idleDaemon: true
    readonly property bool caffeine: stayAwake || !idleDaemon
    function setCaffeine(on) {
        stayAwake = on;
        if (!on && !idleDaemon) { idleDaemon = true; look.restart(); Quickshell.execDetached([helper, "idle"]) }
    }

    // Every 2 seconds: is this session's idle daemon, night light, lock screen or recorder up?
    property bool locked: false
    Process {
        id: namesProc
        command: [root.helper, "running"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (!lines.includes("end")) return;
                root.idleDaemon = lines.includes("hypridle");
                root.nightLight = lines.includes("hyprsunset");
                root.locked = lines.includes("hyprlock") || lines.includes("lumen-lock");
                const rec = lines.find(l => l.startsWith("recording "));
                root.recording = rec !== undefined;
                if (rec) root.recSeconds = parseInt(rec.slice(10)) || 0;
            }
        }
    }
    Timer { id: look; interval: LowPower.on ? 6000 : 2000; running: true; repeat: true; triggeredOnStart: false; onTriggered: namesProc.running = true }
    Component.onCompleted: namesProc.running = true

    // screen recording (gpu-screen-recorder, started by lumen-do record)
    property bool recording: false
    property int recSeconds: 0
    readonly property string recTime: Math.floor(recSeconds / 60) + ":" + String(recSeconds % 60).padStart(2, "0")
    function toggleRecording() {
        if (!recording) { recording = true; recSeconds = 0 } else recording = false;
        Quickshell.execDetached(["sh", "-c", (recording ? "sleep 0.4; " : "") + Quickshell.env("HOME") + "/.local/bin/lumen-do record"]);
        look.restart();
    }
    Timer { interval: 1000; running: root.recording; repeat: true; onTriggered: root.recSeconds++ }

    // night light
    property bool nightLight: false
    function setNightLight(on) {
        nightLight = on; look.restart();
        Quickshell.execDetached([helper, "night", on ? "on" : "off"]);
    }

    Process {
        id: netProc
        command: ["sh", "-c", "nmcli -t radio wifi; nmcli -t -f TYPE,STATE,CONNECTION dev | grep ':connected:' | head -1; nmcli -t -f IN-USE,SIGNAL,SSID dev wifi list --rescan no | grep '^\\*' | head -1; bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo bt:on || echo bt:off"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.wifiOn = lines[0] === "enabled";
                root.netType = ""; root.ssid = ""; root.signal = 0;
                for (const l of lines.slice(1)) {
                    if (l.startsWith("*:")) {
                        const p = l.split(":"); root.signal = parseInt(p[1]) || 0; root.ssid = p.slice(2).join(":");
                    } else if (l.startsWith("bt:")) root.btOn = l === "bt:on";
                    else if (l.includes(":connected:")) {
                        const p = l.split(":");
                        root.netType = p[0] === "wifi" ? "wifi" : p[0] === "ethernet" ? "ethernet" : "";
                        if (!root.ssid) root.ssid = p.slice(2).join(":");
                    }
                }
            }
        }
    }
    // NetworkManager says when something changes; the slow timer is for signal strength.
    Timer { id: netTimer; interval: 700; onTriggered: netProc.running = true }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: netProc.running = true }
    function readNet() { netProc.running = true }
    Process {
        id: netWatch
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: netTimer.restart() }
        onExited: netAgain.start()
    }
    Timer { id: netAgain; interval: 15000; onTriggered: netWatch.running = true }

    Process {
        id: brightProc
        running: true
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(",");
                if (p.length >= 4) { root.hasBrightness = true; root.brightness = parseInt(p[3]) / 100 }
            }
        }
    }
}
