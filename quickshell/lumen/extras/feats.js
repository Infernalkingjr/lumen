.pragma library
// What there is to reach: `of` is which count, `to` how much of it. The counts start when the extra is switched on, except the ones that can be looked up (screenshots, wallpapers, extras)
const FEATS = [
    { id: "shot1", of: "shots", to: 1, name: "Say cheese", about: "Take a screenshot", icon: "photo_camera" },
    { id: "shot50", of: "shots", to: 50, name: "Evidence", about: "50 screenshots", icon: "photo_library" },
    { id: "shot500", of: "shots", to: 500, name: "Somebody should sort these", about: "500 screenshots", icon: "inventory_2" },
    { id: "task10", of: "tasks", to: 10, name: "On a roll", about: "Finish 10 tasks", icon: "check_circle" },
    { id: "task100", of: "tasks", to: 100, name: "List? What list", about: "Finish 100 tasks", icon: "checklist" },
    { id: "focus5", of: "focus", to: 5, name: "Head down", about: "Finish 5 focus timers", icon: "timer" },
    { id: "focus50", of: "focus", to: 50, name: "Do not disturb", about: "Finish 50 focus timers", icon: "self_improvement" },
    { id: "song100", of: "songs", to: 100, name: "Good taste", about: "Hear 100 songs", icon: "music_note" },
    { id: "song1000", of: "songs", to: 1000, name: "It never stops", about: "Hear 1000 songs", icon: "library_music" },
    { id: "theme10", of: "themes", to: 10, name: "Can't decide", about: "Change the theme 10 times", icon: "palette" },
    { id: "wall25", of: "walls", to: 25, name: "Collector", about: "Have 25 wallpapers", icon: "wallpaper" },
    { id: "wins12", of: "windows", to: 12, name: "I can explain", about: "12 windows open at once", icon: "select_window" },
    { id: "space8", of: "spaces", to: 8, name: "Room to think", about: "Windows on 8 workspaces at once", icon: "grid_view" },
    { id: "night1", of: "nights", to: 1, name: "One more minute", about: "Still here at 3 in the morning", icon: "bedtime" },
    { id: "day30", of: "days", to: 30, name: "Regular", about: "Use this computer on 30 days", icon: "calendar_month" },
    { id: "day365", of: "days", to: 365, name: "Part of the furniture", about: "365 days", icon: "chair" },
    { id: "extra20", of: "extras", to: 20, name: "All the switches", about: "20 extras on at once", icon: "toggle_on" },
    { id: "empty1", of: "empty", to: 1, name: "Battery? Fine", about: "Get down to 3%", icon: "battery_alert" }];
const KEPT = ["tasks", "focus", "songs", "themes", "nights", "days", "windows", "spaces", "empty", "shots", "walls", "extras"];
function clean(j) {
    const c = {}, got = {}; for (const k of KEPT) { const n = Math.floor(Number(j?.count?.[k])); c[k] = n > 0 && n < 1e7 ? n : 0 }
    for (const f of FEATS) if (Number(j?.got?.[f.id]) > 0) got[f.id] = Number(j.got[f.id]);
    return { count: c, got: got, day: typeof j?.day === "string" ? j.day.slice(0, 10) : "", night: typeof j?.night === "string" ? j.night.slice(0, 10) : "" };
}
function fresh(s) { return FEATS.filter(f => !s.got[f.id] && s.count[f.of] >= f.to) }
