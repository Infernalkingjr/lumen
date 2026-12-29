pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Numbers for the System widget. Reads /proc and /sys straight, every 3 seconds, only while
// the widget can be seen. The NVIDIA card is left out: asking it would keep it awake.
Singleton {
    id: w
    property real cpu: 0
    property real mem: 0
    property real memUsed: 0      // GB
    property real memTotal: 0
    property int temp: 0
    property real disk: 0
    property real diskUsed: 0     // GB
    property real diskTotal: 0
    property var past: []         // the processor's last 40 readings
    property var last: null
    readonly property string cpuText: Math.round(cpu * 100) + "%"
    readonly property string memText: memUsed.toFixed(memUsed < 10 ? 1 : 0) + "G"
    readonly property string tempText: temp ? temp + "°" : "–"
    readonly property color heat: temp >= 85 ? Theme.red : Theme.yellow

    FileView {
        id: stat; path: "/proc/stat"
        onLoaded: {
            const n = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
            const idle = n[3] + n[4], total = n.reduce((a, b) => a + b, 0);
            if (w.last && total > w.last[1]) {
                w.cpu = 1 - (idle - w.last[0]) / (total - w.last[1]);
                w.past = [...w.past, w.cpu].slice(-40);
            }
            w.last = [idle, total];
        }
    }
    FileView {
        id: meminfo; path: "/proc/meminfo"
        onLoaded: {
            const g = k => parseInt(text().match(new RegExp("^" + k + ":\\s+(\\d+)", "m"))?.[1] ?? 0) / 1048576;
            w.memTotal = g("MemTotal"); w.memUsed = w.memTotal - g("MemAvailable");
            w.mem = w.memTotal ? w.memUsed / w.memTotal : 0;
        }
    }
    // the CPU sensor's folder number changes between boots
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do case \"$(cat \"$d/name\")\" in coretemp|k10temp|zenpower) echo \"$d/temp1_input\"; exit;; esac; done"]
        stdout: StdioCollector { onStreamFinished: heatFile.path = text.trim() }
    }
    FileView { id: heatFile; printErrors: false; onLoaded: w.temp = Math.round(parseInt(text()) / 1000) || 0 }
    Process {
        id: df
        command: ["df", "-B1", "--output=used,avail", "/"]
        stdout: StdioCollector { onStreamFinished: {
            const n = text.trim().split("\n").pop().trim().split(/\s+/).map(Number);
            if (n.length !== 2 || !(n[0] + n[1] > 0)) return;
            w.diskUsed = n[0] / 1e9; w.diskTotal = (n[0] + n[1]) / 1e9; w.disk = n[0] / (n[0] + n[1]);
        } }
    }
    Timer {
        interval: LowPower.on ? 10000 : 3000; repeat: true; running: (!Desktop.covered && Desktop.on && Desktop.isOn("stats")) || (!Lumen.islandHidden && Prefs.pieces.some(p => ["cpu", "mem", "temp"].includes(p))); triggeredOnStart: true
        property int n: 0
        onTriggered: { stat.reload(); meminfo.reload(); if (heatFile.path) heatFile.reload(); if (n++ % 40 === 0) df.running = true }
    }
}
