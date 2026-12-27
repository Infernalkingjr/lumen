.pragma library
// "15 tea", "20m tea", "1h30 call", "2h", "18:30 dinner", "6:30pm dinner" → { minutes, text }, or null.
const LONGEST = 7 * 24 * 60;

function parse(line, now) {
    let m, minutes;
    line = String(line).trim().replace(/^(in|at)\s+/i, "");
    if ((m = /^(\d{1,2}):(\d{2})\s*(am|pm)?(?=\s|$)/i.exec(line)) || (m = /^(\d{1,2})()\s*(am|pm)(?=\s|$)/i.exec(line))) {
        let h = +m[1];
        const min = +(m[2] || 0), half = (m[3] || "").toLowerCase();
        if (min > 59 || h > 23 || (half && (h < 1 || h > 12))) return null;
        if (half) h = h % 12 + (half === "pm" ? 12 : 0);
        const at = new Date(now.getFullYear(), now.getMonth(), now.getDate(), h, min);
        if (at <= now) at.setDate(at.getDate() + 1);
        minutes = Math.ceil((at - now) / 60000);
    } else if ((m = /^(\d{1,3})\s*(?:h|hours?|hrs?)\s*(?:(\d{1,2})\s*(?:m|min|mins|minutes?)?)?(?=\s|$)/i.exec(line))) minutes = m[1] * 60 + +(m[2] || 0);
    else if ((m = /^(\d{1,5})\s*(?:m|min|mins|minutes?)?(?=\s|$)/i.exec(line))) minutes = +m[1];
    else return null;
    if (minutes < 1 || minutes > LONGEST) return null;
    // (a leading dash would look like an option to the command)
    const text = line.slice(m[0].length).replace(/[\u0000-\u001f\u007f]/g, " ").trim().replace(/^(to\s+|[-\s]+)/i, "").slice(0, 120);
    return { minutes: minutes, text: text };
}
function length(min) {
    const h = Math.floor(min / 60), m = min % 60;
    return (h ? h + " h" : "") + (h && m ? " " : "") + (m || !h ? m + " min" : "");
}
