.pragma library
// The thinking behind the island's extras, without any drawing: tests/rules.js checks it.

// ---------- a login code in a notification ----------
// Only where the words really say it: "your code is 123456", "123 456 is your code", "enter 123456 to sign in".
// Better to miss one than to offer a price or a year.
const KEY = "(?:\\b(?:[Cc]ode|CODE|[Pp]asscode|PASSCODE|OTP|[Oo]tp|PIN|[Pp]in|[Oo]ne[- ][Tt]ime (?:[Pp]assword|[Pp]asscode|[Pp]in))|인증번호|코드)";
// (Qt has no lookbehind: what may be in front of a number is in each line below)
const NUM = "((?:[A-Z]{1,2}-)?\\d{4,8}|\\d{3}[ -]\\d{3}|(?=[A-Z]*\\d)(?=\\d*[A-Z])[A-Z0-9]{5,8})(?![\\w%/:-]|[.,]\\d| ?-?\\d)";
const OTHER = /\b(?:promo|promotion|discount|coupon|voucher|gift|referral|invite|error|exit|status|response|zip|postal|post|area|country|qr|bar|source|course|class|product|order|tracking|booking|dress|vs|claude)[- ]?code\b/gi;
const SAID = [
    new RegExp(KEY + "\\b[^.!?\\d\\n]{0,60}?(?:\\bis\\b|[:=–—]|\\s-)\\s*[\"'“*]?" + NUM),
    new RegExp(KEY + "[\\s\"'“*]+" + NUM.replace("\\d{4,8}", "\\d{5,8}")),
    new RegExp("(?:^|[\\s(\"'“*])" + NUM + "[\"'”*]?\\s*(?:is|as|[-–—:])\\s[^.!?\\n]{0,40}" + KEY + "\\b"),
    new RegExp("\\b(?:[Ee]nter|[Uu]se|[Tt]ype)\\s+(?:the\\s+|code\\s+)*" + NUM + "[^.!?\\n]{0,60}(?:verif|sign|log ?in|confirm|" + KEY + ")"),
    new RegExp(KEY + "\\b[^\\d]{0,80}\\n\\s*" + NUM + "\\s*(?:\\n|$)")
];
function code(summary, body) {
    const t = (String(summary ?? "") + "\n" + String(body ?? "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&nbsp;/g, " ").replace(/&\w+;/g, "'")).slice(0, 1000).replace(OTHER, "");
    for (const r of SAID) { const m = r.exec(t); if (m) return m[1] }
    return "";
}
function bare(c) { return c.replace(/^[A-Z]{1,2}-(?=\d)/, "").replace(/[ -]/g, "") }     // what's typed in: G-123456 → 123456

// ---------- times ----------
// "22:00", "8:30", "9 pm" → minutes after midnight, or -1
function minute(s) {
    const m = /^\s*(\d{1,2})(?:[:.](\d\d))?\s*(am|pm)?\s*$/i.exec(String(s ?? "")); if (!m) return -1;
    let h = Number(m[1]); const n = Number(m[2] || 0);
    if (n > 59 || (m[3] ? h < 1 || h > 12 : h > 23)) return -1;
    if (m[3]) h = h % 12 + (/p/i.test(m[3]) ? 12 : 0);
    return h * 60 + n;
}
function hm(n) { return String(Math.floor(n / 60)).padStart(2, "0") + ":" + String(n % 60).padStart(2, "0") }
// from 22:00 to 07:00 goes through midnight. The same twice is never
function between(now, from, to) { return from < 0 || to < 0 || from === to ? false : from < to ? now >= from && now < to : now >= from || now < to }
function span(min) { return min < 60 ? min + " min" : Math.floor(min / 60) + " h" + (min % 60 ? " " + min % 60 : "") }
// days from today to "2027-06-20", or to the next "06-20". null when it isn't a date
function days(today, s) {
    const m = /^\s*(?:(\d{4})-)?(\d\d?)-(\d\d?)\s*$/.exec(String(s ?? "")); if (!m) return null;
    const from = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()), at = y => Date.UTC(y, m[2] - 1, m[3]), y = Number(m[1] || today.getFullYear());
    const d = new Date(at(y)); if (d.getUTCMonth() !== m[2] - 1) return null;
    return Math.round(((!m[1] && at(y) < from ? at(y + 1) : at(y)) - from) / 86400000);
}

// ---------- timetable: [{ day: 1 (Monday) to 7, start, end (minutes), name, room }] ----------
const MOST = 100;
function words(v, max) { return String(v ?? "").replace(/[\x00-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2060-\u206f]+/g, " ").trim().slice(0, max) }
function table(j) {
    if (!Array.isArray(j)) return [];
    return j.slice(0, MOST).map(c => ({ day: Number(c?.day), start: Number(c?.start), end: Number(c?.end), name: words(c?.name, 40), room: words(c?.room, 20) }))
        .filter(c => c.day >= 1 && c.day <= 7 && c.day % 1 === 0 && c.start >= 0 && c.end <= 1440 && c.start < c.end && c.start % 1 === 0 && c.end % 1 === 0 && c.name)
        .sort((a, b) => a.day - b.day || a.start - b.start);
}
// the class that's on and the next one today
function classes(list, day, min) {
    const today = list.filter(c => c.day === day);
    return { now: today.find(c => min >= c.start && min < c.end) ?? null, next: today.find(c => c.start > min) ?? null };
}

// ---------- sun and moon ----------
// 0 new, 0.25 first quarter, 0.5 full. From a known new moon, good to about half a day
function moon(ms) { const p = (ms - Date.UTC(2000, 0, 6, 18, 14)) / (29.530588853 * 86400000); return p - Math.floor(p) }
function moonName(p) { return ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"][Math.round(p * 8) % 8] }
// when the sun comes up and goes down that day, in ms. null where it doesn't (far north). The usual sunrise equation, right to a minute or two
function sun(ms, lat, lon) {
    const R = Math.PI / 180, day = Math.round(ms / 86400000 - 0.5 + lon / 360 - 10957.0) + 0.0008 - lon / 360;      // days since 2000-01-01 12:00
    const M = (357.5291 + 0.98560028 * day) % 360, C = 1.9148 * Math.sin(M * R) + 0.02 * Math.sin(2 * M * R) + 0.0003 * Math.sin(3 * M * R), L = (M + C + 282.9372) % 360;
    const noon = day + 0.0053 * Math.sin(M * R) - 0.0069 * Math.sin(2 * L * R), dec = Math.asin(Math.sin(L * R) * Math.sin(23.4397 * R));
    const w = (Math.sin(-0.833 * R) - Math.sin(lat * R) * Math.sin(dec)) / (Math.cos(lat * R) * Math.cos(dec));
    if (w < -1 || w > 1) return null;
    const half = Math.acos(w) / R / 360, at = d => (d + 10957.5) * 86400000;
    return [at(noon - half), at(noon + half)];
}
function spot(s) {      // "40.7, -74"
    const m = /^\s*(-?\d{1,2}(?:\.\d+)?)\s*[, ]\s*(-?\d{1,3}(?:\.\d+)?)\s*$/.exec(String(s ?? ""));
    return m && Math.abs(m[1]) <= 89 && Math.abs(m[2]) <= 180 ? [Number(m[1]), Number(m[2])] : null;
}
// a time zone's city in zone1970.tab: "+404251-0740023"
function zoneSpot(tab, zone) {
    const l = tab.split("\n").map(x => x.split("\t")).find(x => x[2] === zone), m = l && /^([+-])(\d\d)(\d\d)(\d\d)?([+-])(\d{3})(\d\d)(\d\d)?$/.exec(l[1]);
    return m ? [(m[1] === "-" ? -1 : 1) * (Number(m[2]) + m[3] / 60), (m[5] === "-" ? -1 : 1) * (Number(m[6]) + m[7] / 60)] : null;
}

// ---------- small things ----------
function host(s) { s = String(s ?? "").trim(); return /^[A-Za-z0-9](?:[A-Za-z0-9.-]{0,250}[A-Za-z0-9])?(?::\d{1,5})?$/.test(s) ? s : "" }
function zone(s) { s = String(s ?? "").trim().replace(/ +/g, "_"); return /^[A-Za-z][A-Za-z0-9_+-]*(?:\/[A-Za-z0-9_+-]+){0,2}$/.test(s) ? s : "" }
// "+0530" → minutes
function offset(s) { const m = /^([+-])(\d\d)(\d\d)$/.exec(s.trim()); return m ? (m[1] === "-" ? -1 : 1) * (m[2] * 60 + Number(m[3])) : null }
// people or apps that always come through: the app's name, or a whole name in the first line
function vip(list, app, summary) {
    const flat = s => " " + String(s ?? "").toLowerCase().replace(/[\s.,:;!?()<>"'|\/\\_#@*-]+/g, " ").trim() + " ";
    const a = flat(app), t = flat(summary);
    return String(list ?? "").split(",").map(flat).some(n => n.trim() !== "" && (a === n || t.includes(n)));
}
// Pipewire's name for where a video comes from
function source(name) { return /^(v4l2_|libcamera_)/.test(name) ? "camera" : /portal|screen-?cast|gamescope/i.test(name) ? "screen" : "" }
