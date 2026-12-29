.pragma library
// "Trip 12 June", "Trip June 12 2027", "Exam 2027-03-01", "Party in 10 days" → { name, day }. Without a year it's the next one. Null when there's no day in it.
const MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
function read(text, today) {
    const pad = n => String(n).padStart(2, "0");
    let m, y, mo, d, name;
    if (m = /^(.+?)[\s,:-]+(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(text)) { name = m[1]; y = +m[2]; mo = +m[3]; d = +m[4] }
    else if (m = /^(.+?)[\s,:-]+in (\d{1,4}) (day|week)s?$/i.exec(text)) { const t = new Date(today.getFullYear(), today.getMonth(), today.getDate() + m[2] * (m[3].toLowerCase() === "week" ? 7 : 1)); name = m[1]; y = t.getFullYear(); mo = t.getMonth() + 1; d = t.getDate() }
    else if (m = /^(.+?)[\s,:-]+(\d{1,2})(?:st|nd|rd|th)?\.? ([a-z]{3,9})\.?(?: (\d{4}))?$/i.exec(text)) { name = m[1]; d = +m[2]; mo = MONTHS.indexOf(m[3].slice(0, 3).toLowerCase()) + 1; y = +(m[4] ?? 0) }
    else if (m = /^(.+?)[\s,:-]+([a-z]{3,9})\.? (\d{1,2})(?:st|nd|rd|th)?(?:,? (\d{4}))?$/i.exec(text)) { name = m[1]; d = +m[3]; mo = MONTHS.indexOf(m[2].slice(0, 3).toLowerCase()) + 1; y = +(m[4] ?? 0) }
    else return null;
    if (!mo) return null;
    if (!y) { y = today.getFullYear(); if (new Date(y, mo - 1, d) < today) y++ }
    const t = new Date(y, mo - 1, d);
    return t.getMonth() === mo - 1 && t.getDate() === d ? { name: name.trim().slice(0, 40), day: y + "-" + pad(mo) + "-" + pad(d) } : null;
}
// the year that has just begun, in its first minute, when it wasn't greeted yet. Otherwise 0
function newYear(now, seen) { return now.getMonth() === 0 && now.getDate() === 1 && now.getHours() === 0 && now.getMinutes() === 0 && now.getFullYear() > seen ? now.getFullYear() : 0 }
