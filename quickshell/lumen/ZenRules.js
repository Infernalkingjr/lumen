.pragma library
.import "BindRules.js" as Keys
.import "extras/StudyRules.js" as Study

// Zen: a calm way to study. Its name is only here, and in the file names
var NAME = "Zen";
var STATUSES = ["In " + NAME, "Studying"];
var GREEN = "#2b7d4f", INK = "#ffffff";          // the same in every theme
var CALM = [{ v: "denali-dusk", name: "Dusk", file: "denali-dusk.jpg" }, { v: "denali-glow", name: "Glow", file: "denali-glow.jpg" }, { v: "moonrise", name: "Moonrise", file: "moonrise.jpg" }, { v: "koi-pond", name: "Koi pond" }, { v: "aurora", name: "Aurora" }, { v: "campfire", name: "Campfire" }, { v: "sunset", name: "Sunset" }, { v: "ink-wash", name: "Ink" }];

function file(v) { var c = CALM.filter(function (x) { return x.v === v })[0]; return c && c.file || v + ".live.png" }      // a photo, or one that moves

// every setting and what it starts as. Kept in ~/.config/lumen/zen.json, so no scene, theme or question to Ask reaches it
var START = {
    bar: true, key: "SUPER + ALT + code:52",
    music: true, mute: true, wall: true, picture: "denali-dusk", widgets: true, game: true, notes: true, forum: true, status: STATUSES[0],
    social: true, games: true, video: true, sites: "", sitesOk: "", apps: "", appsOk: ""
};
function good(k, v) {
    var s = START[k];
    if (s === undefined || typeof v !== typeof s) return false;
    if (k === "key") return v === "" || Keys.ok(v);
    if (k === "picture") return CALM.some(function (c) { return c.v === v });
    if (k === "status") return v === "" || STATUSES.indexOf(v) >= 0;
    return typeof v !== "string" || v.length <= 600;
}
function clean(j) {
    var o = {};
    for (var k in START) o[k] = j && Object.prototype.hasOwnProperty.call(j, k) && good(k, j[k]) ? j[k] : START[k];
    return o;
}

// what has to be put back, from ~/.cache/lumen/zen.json. Nothing in it is trusted
function owed(j) {
    if (!j || typeof j !== "object") return null;
    var list = function (l) { return Array.isArray(l) ? l.slice(0, 60) : [] }, s = j.status;
    return {
        on: j.on === true, since: Number(j.since) || 0, here: String(j.here || ""), game: j.game === true, music: j.music === true,
        aside: list(j.aside).filter(function (w) { return w && /^[0-9a-f]{1,16}$/i.test(w.a) && Number.isInteger(w.ws) && w.ws > 0 && w.ws < 100000 }).map(function (w) { return { a: w.a, ws: w.ws } }),
        muted: list(j.muted).filter(function (m) { return m && typeof m.k === "string" && m.k && m.k.length <= 200 && Number.isInteger(m.id) }).map(function (m) { return { k: m.k, id: m.id } }),
        status: s && STATUSES.indexOf(s.put) >= 0 && typeof s.was === "string" ? { put: s.put, was: s.was.slice(0, 40), until: Number(s.until) || 0 } : null
    };
}
// anything left to do?
function rest(o) { return !!o && (o.on || o.game || o.music || o.aside.length > 0 || o.muted.length > 0 || o.status !== null) }

function words(t) { return String(t).toLowerCase().split(/[,\n]/).map(function (w) { return w.trim() }).filter(function (w) { return w }) }
// is one of these names (a window's class, an app's name) in the list somebody typed?
function named(names, list) {
    var l = words(list);
    return names.some(function (n) { n = String(n || "").toLowerCase(); return n && l.some(function (w) { return n === w || w.length > 3 && n.indexOf(w) >= 0 }) });
}
function add(list, name) { name = String(name).replace(/[,\n]/g, " ").trim(); return !name || words(list).indexOf(name.toLowerCase()) >= 0 ? list : (list.trim() ? list.trim().replace(/,$/, "") + ", " : "") + name }

// ---------- apps ----------
var SOCIAL = /discord|vesktop|legcord|webcord|armcord|telegram|signal|whatsapp|zapzap|messenger|caprine|instagram|snapchat|tiktok|facebook|reddit|(^|[^a-z])(x|twitter)\.com|bluesky|bsky|threads\.net/i;
var GAMES = /^steam$|steam_app|steamwebhelper|minecraft|prismlauncher|multimc|modrinth|lunarclient|gamescope|lutris|heroic|roblox|sober|vinegar|itch|retroarch|bottles|\.exe$/i;
var VIDEO = /youtube|netflix|twitch|disneyplus|primevideo|hulu/i;
// why an app is blocked: social, games, video or yours. "" is fine
function app(id, name, categories, p) {
    if (!id || named([id, name], p.appsOk)) return "";
    if (named([id, name], p.apps)) return "yours";
    if (p.social && SOCIAL.test(id)) return "social";
    if (p.games && (GAMES.test(id) || (categories || []).indexOf("Game") >= 0)) return "games";
    if (p.video && VIDEO.test(id)) return "video";
    return "";
}

// ---------- sites, by the title of the tab in front ----------
var BROWSER = /firefox|zen|librewolf|floorp|waterfox|mullvad|chrom|brave|vivaldi|opera|edge|epiphany|falkon|qutebrowser|helium/i;
var TAIL = /\s+[-\u2013\u2014]\s+(google chrome|chromium|mozilla firefox|firefox|brave|vivaldi|opera|microsoft edge|zen browser|librewolf|floorp|waterfox|helium|qutebrowser)( \S+)?$/i;
var SITES = {
    social: ["instagram", "tiktok", "facebook", "snapchat", "reddit", "discord", "x", "twitter", "threads", "bluesky", "pinterest", "tumblr", "whatsapp", "whatsapp web", "telegram", "telegram web", "messenger", "9gag",
             "instagram photos and videos", "tiktok make your day", "reddit the heart of the internet"],
    games: ["roblox", "poki", "coolmath games", "cool math games", "crazygames", "crazy games", "steam", "chess.com", "miniclip", "friv", "itch.io", "krunker", "krunker.io", "slither.io", "agar.io", "armor games", "kongregate", "now.gg"],
    video: ["youtube", "netflix", "twitch", "disney+", "hulu", "prime video", "crunchyroll", "youtube shorts"]
};
// the words a site calls itself are the first or the last part of its titles. In the middle, or inside a sentence, they're about something else
function site(title, p) {
    var t = String(title || "").replace(TAIL, "").replace(/^\s*[\u2022\u25cf]\s*/, "").replace(/^\(\d+\+?\)\s*/, "").trim();
    if (!t) return "";
    if (Study.site(t, words(p.sitesOk))) return "";
    var own = Study.site(t, words(p.sites));
    if (own) return own;
    var part = t.toLowerCase().split(/\s+[-\u2013\u2014|\u00b7\u2022:\/]\s+|\s*\|\s*|:\s+/).map(function (s) { return s.trim() }).filter(function (s) { return s }), last = part[part.length - 1];
    if (/\bnews\b|\btimes\b|\breuters\b|\bpost\b/.test(last)) return "";      // news stays, also when it's about one of them
    if (/^r\/\w+$/.test(last)) return p.social && !Study.site("reddit", words(p.sitesOk)) ? "reddit" : "";      // its pages only say r/name
    for (var k in SITES) if (p[k]) for (var i of [0, part.length - 1]) if (SITES[k].indexOf(part[i]) >= 0 && !(i === 0 && part.length > 1 && part[0] === "x")) return part[i];
    return "";
}

// ---------- sound ----------
// what a sound's app is called
function who(p) { p = p || {}; return String(p["application.name"] || p["application.process.binary"] || p["node.name"] || "").slice(0, 200) }
// hum plays the music, and short sounds of the computer itself are over before anybody could allow them
function own(name) { return /^hum(\.py)?$/i.test(name) || /^(pw-play|pw-cat|paplay|quickshell|qs|lumen.*|libcanberra)$/i.test(name) }
