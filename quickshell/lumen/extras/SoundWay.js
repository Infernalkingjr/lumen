.pragma library
// Whose sound it is, for Duck and EvenLoud
function name(p) { p = p || {}; return String(p["application.name"] || p["application.process.binary"] || p["node.name"] || "").slice(0, 80) }
function same(p, names) {
    p = p || {}; const short = s => String(s || "").toLowerCase().replace(/[^\p{L}\p{N}]/gu, ""), all = [p["application.name"], p["application.process.binary"], p["application.id"], p["node.name"]].map(short).filter(s => s);
    return names.map(short).some(n => n.length > 1 && all.some(a => a === n || n.length > 3 && a.includes(n) || a.length > 3 && n.includes(a)));
}
// A peak as Quickshell says it: from 0 to 1 the way sliders count, and before the app's own slider. Under this it's as good as silent
const FAINT = 0.2;
// where an app's slider should be, for its loud parts (`peak`) to come out at `want` of the most there is
function slider(peak, want) { return Math.max(0.3, Math.min(1, Math.cbrt(want) / Math.max(0.05, peak))) }
// Quickshell can't listen to an app that sends one channel only
function hears(n) { return ((n.audio && n.audio.channels) || []).length > 1 }
