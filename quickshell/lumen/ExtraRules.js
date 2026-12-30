.pragma library
.import "extras/island.js" as Island
.import "extras/island2.js" as Island2
.import "extras/music.js" as Music
.import "extras/windows.js" as Windows
.import "extras/looks.js" as Looks
.import "extras/looks2.js" as Looks2
.import "extras/tools.js" as Tools
.import "extras/tools2.js" as Tools2
.import "extras/together.js" as Together
.import "extras/school.js" as School
.import "extras/round3.js" as Round3
.import "extras/round4.js" as Round4
.import "extras/round5.js" as Round5
.import "extras/round6.js" as Round6
.import "extras/round7.js" as Round7
// Every extra there is, and what its options can be. An extra:
//   { id, n: [its numbers on the idea list], name, about, icon, group, kind, file, weird, needs, opts }
//   kind   service: loaded once while it's on · piece: for the bar · widget: on the wallpaper · wall: over the wallpaper, per screen · tool: a window that's opened
//          core: no file of its own, some other part of Lumen looks at Extras.on(id)
//   does   [{ id, name, about, icon }]: what the launcher can ask of it while it's on. Its file hears it from Extras.act(id, what)
//   weird  shown on the "Weird things" page
//   needs  a program it can't do without
//   alone  a word: of the ones with the same, only one can be on
//   opts   [{ key, name, type: "switch" | "choice" | "text" | "number" | "key" | "do" | "app", start, options: [{ v, name }], min, max, about, enter: true (a text that only counts after Enter) }]
//          key: a shortcut, see HotKey.qml · do: something from the action button's list · app: one of the apps
//   keys   true: it takes a key that isn't a "key" option, and the settings say when that one is taken
//   window a service that has a window too: its file shows it while Extras.windows has its id
const LIST = [].concat(Island.LIST, Island2.LIST, Music.LIST, Windows.LIST, Looks.LIST, Looks2.LIST, Tools.LIST, Tools2.LIST, Together.LIST, School.LIST, Round3.LIST, Round4.LIST, Round5.LIST, Round6.LIST, Round7.LIST);
const GROUPS = [
    { id: "island", name: "Island", icon: "schedule" }, { id: "bar", name: "Bar pieces", icon: "dashboard_customize" }, { id: "notifs", name: "Notifications", icon: "notifications" },
    { id: "music", name: "Music and sound", icon: "music_note" }, { id: "lock", name: "Lock screen", icon: "lock" }, { id: "windows", name: "Windows", icon: "select_window" },
    { id: "launcher", name: "Launcher", icon: "search" }, { id: "input", name: "Keys and mouse", icon: "keyboard" }, { id: "looks", name: "Looks", icon: "palette" },
    { id: "wall", name: "Wallpaper", icon: "image" }, { id: "widgets", name: "Widgets", icon: "widgets" }, { id: "shots", name: "Screenshots and video", icon: "screenshot_region" },
    { id: "files", name: "Files", icon: "folder" }, { id: "system", name: "System", icon: "memory" }, { id: "school", name: "School", icon: "school" },
    { id: "calm", name: "Time and calm", icon: "self_improvement" }, { id: "smart", name: "AI", icon: "chat" }, { id: "together", name: "Friends", icon: "group" }
];
// a few that go together, for one click. Only ones that work right away: no program to install, nothing that
// records the screen or a microphone or sends anything of yours, and no two that can't be on at once
const PACKS = [
    { id: "everyday", name: "Everyday", icon: "bolt", about: "Small things that make notifications and screenshots nicer", has: ["codes", "snooze", "bigpics", "swipeaway", "cardopens", "oneprogress", "pinshot", "measure"] },
    { id: "school", name: "School", icon: "school", about: "Your timetable, homework and grades, and tools for maths and chemistry", has: ["timetable", "quietclass", "homework", "packbag", "grades", "cards", "solver", "graph", "formulas", "elements"] },
    { id: "music", name: "Music", icon: "music_note", about: "The desktop goes along with what's playing", has: ["wallbars", "beatborder", "recordplayer", "duck", "callquiet", "sleeptimer", "songhistory", "topsongs"] },
    { id: "games", name: "Games", icon: "sports_esports", about: "Quiet while you play, your Minecraft server and worlds on the desktop", has: ["gamequiet", "servercard", "mapwall", "mouselow"] },
    { id: "looks", name: "Looks", icon: "palette", about: "Glass, round corners and a wallpaper that goes soft", has: ["glassy", "roundscreen", "wallblur", "rollnums", "loginfade", "snap"] },
    { id: "calm", name: "Calm", icon: "self_improvement", about: "Breaks, quiet sounds and a line about your day", has: ["lookaway", "stretch", "noise", "breathe", "onething", "backto", "dayline"] }
];
const KEY = /^((SUPER \+ )?(CTRL \+ )?(ALT \+ )?(SHIFT \+ )?code:\d{1,3})?$/;
const KINDS = ["service", "piece", "widget", "wall", "tool", "core"];
function get(id) { return LIST.find(e => e.id === id) || null }
function opt(id, key) { return ((get(id) || {}).opts || []).find(o => o.key === key) || null }
function ok(o, v) {
    if (o.type === "switch") return typeof v === "boolean";
    if (o.type === "choice") return o.options.some(x => x.v === v);
    if (o.type === "number") return typeof v === "number" && isFinite(v) && v >= (o.min ?? 0) && v <= (o.max ?? 1000000);
    if (o.type === "key") return typeof v === "string" && KEY.test(v);
    return typeof v === "string" && v.length <= (o.max ?? 400) && !/[\x00-\x09\x0b-\x1f]/.test(v);
}
function value(id, key, v) { const o = opt(id, key); return !o ? undefined : ok(o, v) ? v : o.start }
function clean(j) {
    const out = {};
    if (j && typeof j === "object") for (const e of LIST) {
        const was = Object.keys(j).includes(e.id) ? j[e.id] : null, c = {};
        if (!was || typeof was !== "object") continue;
        if (was.on === true) c.on = true;
        for (const o of e.opts || []) if (Object.keys(was).includes(o.key) && ok(o, was[o.key]) && was[o.key] !== o.start) c[o.key] = was[o.key];
        if (Object.keys(c).length) out[e.id] = c;
    }
    return out;
}
