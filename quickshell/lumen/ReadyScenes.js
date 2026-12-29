.pragma library
.import "SceneRules.js" as Rules
// The scenes that come with Lumen. Each has its own theme (themes/<id>-scene.json) and moving wallpaper (live/<id>.frag).
// Widgets are placed for a 1920x1080 screen: LayoutRules.fit moves them for others. Only ones that show nothing personal.
const FLOAT = { original: false, attach: false };
const all = [
    { id: "moonrise", name: "Moonrise", about: "Snowy peaks and a gold moon", wall: "moonrise.jpg", colours: ["#15161f", "#1f202c", "#f5d58a", "#f1edf2"],
      prefs: Object.assign({}, FLOAT, { pieces: ["workspaces", "clock", "cover", "title", "network", "battery"] }),
      widgets: { clock: ["card", 66, 84, 330, 190], weather: ["glass", 84, 846, 268, 190], todo: ["glass", 372, 846, 268, 190], music: ["glass", 1568, 846, 268, 80] } },
    { id: "campfire", name: "Campfire", about: "Sparks over dark woods", colours: ["#120f10", "#1c1717", "#ff9445", "#f3e8df"],
      prefs: { original: false, font: "Google Sans Flex Freeze", barFont: "Google Sans Flex Freeze", bigFont: "Google Sans Flex Freeze" },
      widgets: { clock: ["bare", 60, 90, 330, 190], music: ["glass", 1592, 90, 268, 80], weather: ["glass", 1592, 190, 268, 190] } },
    { id: "koi-pond", name: "Koi Pond", about: "Fish going round under the lilies", colours: ["#08262a", "#0e3337", "#ff8a55", "#e9f4ee"],
      prefs: Object.assign({}, FLOAT, { barSize: 30, info: "icons", percent: true, font: "Google Sans Flex Freeze", barFont: "Google Sans Flex Freeze", bigFont: "Google Sans Flex Freeze" }),
      widgets: { clock: ["tile", 60, 90, 170, 170], month: ["tile", 60, 300, 170, 170], music: ["tile", 1690, 850, 170, 170] } },
    { id: "orbit", name: "Orbit", about: "A ringed planet, dot by dot", colours: ["#0a0a0b", "#141414", "#e8a878", "#f0ebe4"],
      prefs: Object.assign({}, FLOAT, { ink: "black", info: "text", seconds: true, percent: true, barFont: "Space Mono", font: "Space Mono", bigFont: "Doto" }),
      widgets: { clock: ["bare", 90, 120, 420, 200], stats: ["bare", 90, 820, 270, 142] } },
    { id: "ink-wash", name: "Ink Wash", about: "Brushed mountains, light colours", colours: ["#f0e9da", "#e6dece", "#b5341f", "#25282d"],
      prefs: Object.assign({}, FLOAT, { barSize: 30, corners: "soft", network: false, date: true }),
      widgets: { clock: ["glass", 80, 110, 268, 132], todo: ["glass", 80, 278, 268, 110] } },
    { id: "overworld", name: "Overworld", about: "Pixel hills on a nice day", colours: ["#14283f", "#1c3553", "#ffd966", "#f3f7ee"], cursor: "pixel",
      prefs: { original: false, place: "bottom", attach: false, corners: "square", edge: true, spaces: "numbers", info: "text", percent: true, network: false, barFont: "Silkscreen", font: "Pixelify Sans", bigFont: "Silkscreen" },
      widgets: { clock: ["bare", 70, 80, 420, 190], todo: ["board", 70, 310, 300, 150], music: ["board", 1430, 340, 420, 196] } },
    { id: "blueprint", name: "Blueprint", about: "A gearbox that really turns", colours: ["#0c2747", "#123359", "#9fd0ff", "#eaf2fb"],
      prefs: { original: false, side: "left", attach: false, corners: "soft", edge: true, info: "text", spaces: "numbers", seconds: true, barFont: "Space Mono", font: "Space Mono", bigFont: "Space Mono" },
      widgets: { clock: ["glass", 70, 110, 268, 132], month: ["glass", 1650, 525, 200, 182], stats: ["glass", 1582, 760, 268, 168] } },
    { id: "rainy-window", name: "Rainy Window", about: "Streetlights through wet glass", colours: ["#0f131c", "#171c28", "#f0a860", "#e6e9f0"],
      prefs: { original: false },
      widgets: { clock: ["bare", 80, 90, 330, 190], weather: ["glass", 80, 790, 268, 190], music: ["glass", 1572, 900, 268, 80] } },
    { id: "phosphor", name: "Phosphor", about: "An old green screen", colours: ["#050c08", "#0b1710", "#52f588", "#b9f5c9"],
      prefs: { original: false, side: "left", attach: false, barSize: 30, corners: "square", edge: true, info: "full", spaces: "numbers", seconds: true, day: true, barFont: "VT323", font: "VT323", bigFont: "VT323" },
      widgets: { clock: ["bare", 60, 90, 323, 172], stats: ["board", 1510, 90, 340, 210], music: ["board", 60, 824, 420, 196] } }
];
function scenes(dir) {
    return all.map(r => {
        const w = {}; for (const id in r.widgets) { const [look, x, y, a, b] = r.widgets[id]; w[id] = { on: true, look: look, x: x, y: y, size: [a, b] } }
        const s = Rules.scene({ name: r.name, theme: r.id + "-scene", wallpaper: dir + "/" + (r.wall || r.id + ".live.png"), cursor: r.cursor, prefs: r.prefs,
            colours: { bg: r.colours[0], surface: r.colours[1], accent: r.colours[2], text: r.colours[3] }, layout: { screen: [1920, 1080], widgets: w }, others: "stay" });
        return Object.assign(s, { ready: r.id, about: r.about });
    });
}
// what isn't about the look of a scene stays the way someone has it
const KEEP = ["textSize", "opacity", "dock", "dockHide", "dockSize", "dockPins"];
function dressed(s, now, cursor) {
    const p = Object.assign({}, s.prefs); for (const k of KEEP) if (k in now && !(k in p)) p[k] = now[k];
    return Object.assign({}, s, { prefs: p, cursor: s.cursor ?? cursor });
}
