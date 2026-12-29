.pragma library
// What the launcher answers by itself: "10 usd in krw", "5 miles in km", "time in tokyo", and the settings by name.
const SIGNS = { "$": "USD", "€": "EUR", "£": "GBP", "¥": "JPY", "₩": "KRW", "₹": "INR", "₺": "TRY", "฿": "THB" };
const MONEY = {
    dollar: "USD", dollars: "USD", buck: "USD", bucks: "USD", euro: "EUR", euros: "EUR", pound: "GBP", pounds: "GBP", quid: "GBP", won: "KRW", yen: "JPY", yuan: "CNY", rmb: "CNY", rupee: "INR", rupees: "INR", franc: "CHF", francs: "CHF", lira: "TRY",
    baht: "THB", peso: "MXN", pesos: "MXN", rand: "ZAR", zloty: "PLN", krona: "SEK", krone: "NOK", shekel: "ILS", shekels: "ILS", real: "BRL", ringgit: "MYR", rupiah: "IDR", forint: "HUF"
};
// each with how many of the first one it is. Temperature has its own sums
const UNITS = [
    { kind: "length", list: [[1, "m", "metre", "metres", "meter", "meters"], [0.001, "mm", "millimetre", "millimetres", "millimeter", "millimeters"], [0.01, "cm", "centimetre", "centimetres", "centimeter", "centimeters"], [1000, "km", "kilometre", "kilometres", "kilometer", "kilometers"],
                             [0.0254, "in", "inch", "inches", "\""], [0.3048, "ft", "foot", "feet", "'"], [0.9144, "yd", "yard", "yards"], [1609.344, "mi", "mile", "miles"], [1852, "nmi", "nautical mile", "nautical miles"], [9.4607304725808e15, "ly", "light year", "light years"]] },
    { kind: "weight", list: [[1, "g", "gram", "grams"], [0.001, "mg", "milligram", "milligrams"], [1000, "kg", "kilo", "kilos", "kilogram", "kilograms"], [1e6, "t", "tonne", "tonnes"], [28.349523125, "oz", "ounce", "ounces"], [453.59237, "lb", "lbs", "pound", "pounds"], [6350.29318, "st", "stone", "stones"]] },
    { kind: "volume", list: [[1, "l", "litre", "litres", "liter", "liters"], [0.001, "ml", "millilitre", "millilitres", "milliliter", "milliliters"], [0.01, "cl"], [0.1, "dl"], [3.785411784, "gal", "gallon", "gallons"], [0.946352946, "qt", "quart", "quarts"], [0.473176473, "pt", "pint", "pints"],
                             [0.2365882365, "cup", "cups"], [0.0295735295625, "fl oz", "fluid ounce", "fluid ounces"], [0.01478676478125, "tbsp", "tablespoon", "tablespoons"], [0.00492892159375, "tsp", "teaspoon", "teaspoons"]] },
    { kind: "area", list: [[1, "m2", "sqm", "square metres", "square meters"], [1e6, "km2", "square kilometres", "square kilometers"], [0.09290304, "sqft", "ft2", "square feet"], [4046.8564224, "acre", "acres"], [10000, "ha", "hectare", "hectares"], [2589988.110336, "square miles", "mi2"]] },
    { kind: "speed", list: [[1, "m/s", "mps"], [1 / 3.6, "km/h", "kmh", "kph"], [0.44704, "mph"], [1852 / 3600, "kn", "knot", "knots"], [0.3048, "ft/s"]] },
    { kind: "time", list: [[1, "s", "sec", "second", "seconds"], [0.001, "ms", "millisecond", "milliseconds"], [60, "min", "minute", "minutes"], [3600, "h", "hour", "hours"], [86400, "day", "days"], [604800, "week", "weeks"], [31557600, "year", "years"]] },
    { kind: "data", list: [[1, "b", "byte", "bytes"], [1e3, "kb"], [1e6, "mb"], [1e9, "gb"], [1e12, "tb"], [1024, "kib"], [1048576, "mib"], [1073741824, "gib"], [1099511627776, "tib"], [0.125, "bit", "bits"], [125000, "mbit"], [125000000, "gbit"]] },
    { kind: "power", list: [[1, "w", "watt", "watts"], [1000, "kw", "kilowatt", "kilowatts"], [745.69987158227, "hp", "horsepower"]] },
    { kind: "energy", list: [[1, "j", "joule", "joules"], [1000, "kj"], [4.184, "cal", "calorie", "calories"], [4184, "kcal"], [3600000, "kwh"]] },
    { kind: "pressure", list: [[1, "pa"], [1000, "kpa"], [100000, "bar"], [6894.757293168, "psi"], [101325, "atm"]] },
    { kind: "heat", list: [[0, "°c", "c", "celsius"], [0, "°f", "f", "fahrenheit"], [0, "k", "kelvin"]] }
];
function unit(w) { for (const u of UNITS) for (const l of u.list) if (l.indexOf(w) > 0) return { kind: u.kind, by: l[0], name: u.kind === "heat" && l[1] !== "k" ? l[1].toUpperCase() : l[1] === "k" ? "K" : l[1] }; return null }
function shown(u, n) { return u.kind === "data" && u.name.length < 4 ? u.name.toUpperCase().replace("IB", "iB") : ["cup", "acre", "day", "week", "year", "byte"].includes(u.name) && n !== 1 ? u.name + "s" : u.name }
function code(w, known) { const c = SIGNS[w] || MONEY[w] || w.toUpperCase(); return known.includes(c) ? c : "" }
const CODES = ["USD", "EUR", "GBP", "KRW", "JPY", "CNY", "CHF", "AUD", "CAD", "NZD", "SEK", "NOK", "DKK", "ISK", "PLN", "CZK", "HUF", "RON", "TRY", "ILS", "INR", "IDR", "MYR", "PHP", "SGD", "THB", "HKD", "MXN", "BRL", "ZAR"];
// 1234.5 → "1,234.5", with as many figures as say something
function nice(n, money) {
    const a = Math.abs(n); if (a !== 0 && (a >= 1e15 || a < 1e-6)) return n.toExponential(4).replace(/\.?0+e/, "e");
    const s = money ? n.toFixed(a >= 1000 ? 0 : a >= 0.01 || a === 0 ? 2 : 6) : String(+n.toPrecision(a >= 1e6 ? 10 : 7)), [i, d] = s.split(".");
    return i.replace(/\B(?=(\d{3})+$)/g, ",") + (d && !(money && /^0+$/.test(d)) ? "." + d : "");
}
function number(s) {
    s = s.replace(/\s/g, ""); if (!s) return 1;
    if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(s)) s = s.replace(/,/g, ""); else s = s.replace(",", ".");
    return /^-?\d*\.?\d+$/.test(s) ? Number(s) : NaN;
}
// { money, n, from, to } or { units, … , answer }, or null when it isn't one
function convert(q) {
    q = q.trim().toLowerCase().replace(/^(-?)([$€£¥₩₹₺฿])\s*([\d.,]+)/, "$1$3 $2");       // $10 is 10 $
    const m = /^(-?[\d.,\s]*)\s*([^\d.,\s-][^\d]*?2?)\s+(?:in|to|into|as|=)\s+(\S.*)$/.exec(q);
    if (!m) return null;
    const n = number(m[1]), a = m[2].trim(), b = m[3].trim();
    if (!isFinite(n)) return null;
    const ua = unit(a), ub = unit(b);
    if (ua && ub && ua.kind === ub.kind) {
        let v;
        if (ua.kind === "heat") { const k = ua.name === "K" ? n : ua.name === "°F" ? (n - 32) * 5 / 9 + 273.15 : n + 273.15; v = ub.name === "K" ? k : ub.name === "°F" ? (k - 273.15) * 9 / 5 + 32 : k - 273.15; v = Math.round(v * 100) / 100 }
        else v = n * ua.by / ub.by;
        return { text: nice(n) + " " + shown(ua, n) + " = " + nice(v) + " " + shown(ub, v), copy: String(+v.toPrecision(10)) };
    }
    const ca = code(a, CODES), cb = code(b, CODES);
    return ca && cb && ca !== cb ? { money: true, n, from: ca, to: cb } : null;
}
function money(c, r) {       // r: { date, rates } for one dollar
    const f = k => k === "USD" ? 1 : r?.rates?.[k]; if (!(f(c.from) > 0) || !(f(c.to) > 0)) return null;
    const v = c.n / f(c.from) * f(c.to); return { text: nice(c.n, true) + " " + c.from + " = " + nice(v, true) + " " + c.to, copy: v.toFixed(Math.abs(v) >= 1 ? 2 : 6).replace(/\.00$/, "") };
}

// ---------- time somewhere ----------
// the zones are named after one city each. These are the others people ask for
const MORE = { "beijing": "Asia/Shanghai", "shenzhen": "Asia/Shanghai", "guangzhou": "Asia/Shanghai", "osaka": "Asia/Tokyo", "kyoto": "Asia/Tokyo", "busan": "Asia/Seoul", "incheon": "Asia/Seoul", "jeju": "Asia/Seoul", "korea": "Asia/Seoul", "south korea": "Asia/Seoul", "mumbai": "Asia/Kolkata", "delhi": "Asia/Kolkata", "new delhi": "Asia/Kolkata", "bangalore": "Asia/Kolkata", "islamabad": "Asia/Karachi", "lahore": "Asia/Karachi", "hanoi": "Asia/Ho_Chi_Minh", "bali": "Asia/Makassar", "abu dhabi": "Asia/Dubai", "tel aviv": "Asia/Jerusalem", "mecca": "Asia/Riyadh",
    "san francisco": "America/Los_Angeles", "la": "America/Los_Angeles", "seattle": "America/Los_Angeles", "las vegas": "America/Los_Angeles", "san diego": "America/Los_Angeles", "california": "America/Los_Angeles", "nyc": "America/New_York", "new york city": "America/New_York", "boston": "America/New_York", "miami": "America/New_York", "washington": "America/New_York", "atlanta": "America/New_York", "philadelphia": "America/New_York", "orlando": "America/New_York", "houston": "America/Chicago", "dallas": "America/Chicago", "austin": "America/Chicago", "texas": "America/Chicago", "salt lake city": "America/Denver", "montreal": "America/Toronto", "ottawa": "America/Toronto", "calgary": "America/Edmonton", "rio": "America/Sao_Paulo", "rio de janeiro": "America/Sao_Paulo", "brasilia": "America/Sao_Paulo", "hawaii": "Pacific/Honolulu", "alaska": "America/Anchorage",
    "uk": "Europe/London", "england": "Europe/London", "manchester": "Europe/London", "edinburgh": "Europe/London", "munich": "Europe/Berlin", "hamburg": "Europe/Berlin", "frankfurt": "Europe/Berlin", "barcelona": "Europe/Madrid", "milan": "Europe/Rome", "venice": "Europe/Rome", "geneva": "Europe/Zurich", "saint petersburg": "Europe/Moscow", "ankara": "Europe/Istanbul", "canberra": "Australia/Sydney", "abuja": "Africa/Lagos", "cape town": "Africa/Johannesburg", "marrakesh": "Africa/Casablanca", "utc": "Etc/UTC", "gmt": "Etc/UTC" };
// zone.tab and iso3166.tab → [{ name, zone, land }]. A country that has one zone can be asked for by its name
function places(zones, lands) {
    const land = {}, out = [], count = {};
    for (const l of lands.split("\n")) if (l && l[0] !== "#") { const p = l.split("\t"); land[p[0]] = p[1] }
    const rows = zones.split("\n").filter(l => l && l[0] !== "#").map(l => l.split("\t"));
    for (const p of rows) count[p[0]] = (count[p[0]] || 0) + 1;
    for (const p of rows) { const name = p[2].split("/").pop().replace(/_/g, " "); out.push({ name, zone: p[2], land: land[p[0]] ?? "" }); if (count[p[0]] === 1 && land[p[0]]) out.push({ name: land[p[0]], zone: p[2], land: "" }) }
    for (const n in MORE) out.push({ name: n.length < 4 ? n.toUpperCase() : n.replace(/\b\w/g, c => c.toUpperCase()), zone: MORE[n], land: "" });
    return out;
}
// "time in tokyo", "tokyo time", "what time is it in tokyo", or the city by itself
function where(q, list) {
    q = q.trim().toLowerCase().replace(/\?$/, "");
    const m = /^(?:(?:what(?:'s| is)? (?:the )?)?time(?: is it)? (?:in|at) |zone )(.{2,40})$/.exec(q) || /^(.{2,40}) time$/.exec(q), w = (m ? m[1] : q).trim();
    if (!m && w.length < 4) return null;
    return list.find(p => p.name.toLowerCase() === w) || (m && w.length > 2 ? list.find(p => p.name.toLowerCase().startsWith(w)) : null) || null;
}
// "+0900" and the time here → "Tomorrow, 7 hours ahead"
function minutes(o) { const m = /^([+-])(\d\d)(\d\d)$/.exec(o); return m ? (m[1] === "-" ? -1 : 1) * (+m[2] * 60 + +m[3]) : NaN }
function ahead(there, here) {
    const d = there - here, a = Math.abs(d), h = Math.floor(a / 60), m = a % 60;
    return d === 0 ? "The same as here" : (h ? h + (h === 1 && !m ? " hour" : m ? " h" : " hours") : "") + (m ? (h ? " " : "") + m + " min" : "") + (d > 0 ? " ahead" : " behind");
}

// ---------- settings ----------
function all(s, re) { const out = []; let m; while ((m = re.exec(s))) out.push(m); return out }      // QML has no matchAll
// Every setting there is, out of the pages' own files, so this can't forget a new one: [{ page, icon, name, where }]
function settings(files, pages) {
    const names = {}, out = [];
    for (const m of all(pages, /\{ id: "(\w+)", icon: "(\w+)", name: "([^"]+)"/g)) { names[m[1]] = m[3]; out.push({ page: m[1], icon: m[2], name: m[3], about: "Settings", where: "" }) }
    for (const f of files) {
        let page = "";
        for (const l of f.split("\n")) {
            const g = /^ {8}id: (\w+)$/.exec(l); if (g) page = names[g[1]] ? g[1] : "";
            if (page) for (const m of all(l, /icon: "(\w+)"; title: "([^"]+)"/g)) out.push({ page, icon: m[1], name: m[2], about: "Settings, " + names[page], where: (/where: "([^"]*)"/.exec(l) || ["", ""])[1], find: m[2].toLowerCase() });
        }
    }
    return out;
}
function find(list, q) {
    const words = q.replace(/^settings?\s+/, "").split(/\s+/).filter(w => w); if (!words.length) return [];
    return list.map(s => { const n = s.name.toLowerCase(), all = n + " " + s.where; return { s, by: n.startsWith(words.join(" ")) ? 3 : words.every(w => n.includes(w)) ? 2 : words.every(w => all.includes(w)) ? 1 : 0 } }).filter(x => x.by).sort((a, b) => b.by - a.by).map(x => x.s);
}
// what dictionaryapi.dev sends → up to four { text, kind }
function meanings(j) {
    if (!Array.isArray(j)) return [];
    const out = [];
    for (const e of j) for (const m of e?.meanings ?? []) { const d = (m.definitions ?? [])[0]; if (typeof d?.definition === "string") out.push({ text: d.definition.replace(/\s+/g, " ").trim().slice(0, 300), kind: String(m.partOfSpeech ?? "").slice(0, 20) }) }
    if (out.length === 1) for (const d of j[0].meanings[0].definitions.slice(1, 3)) if (typeof d.definition === "string") out.push({ text: d.definition.replace(/\s+/g, " ").trim().slice(0, 300), kind: out[0].kind });
    return out.slice(0, 4);
}
function fileIcon(n) {
    const e = n.toLowerCase().split(".").pop();
    for (const [i, l] of [["image", "png jpg jpeg webp gif svg bmp heic avif"], ["movie", "mp4 mkv webm mov avi m4v"], ["music_note", "mp3 flac ogg opus wav m4a"], ["picture_as_pdf", "pdf"], ["description", "txt md doc docx odt rtf"], ["table", "csv xls xlsx ods"],
                          ["slideshow", "ppt pptx odp"], ["folder_zip", "zip tar gz xz zst 7z rar jar"], ["code", "js ts py qml c h cpp rs go java kt sh lua html css json toml yaml yml"]]) if (l.split(" ").includes(e)) return i;
    return "draft";
}
