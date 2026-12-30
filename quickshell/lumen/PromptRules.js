.pragma library
// What the password prompt says. It only knows what polkit hands over: a sentence, the action's name and whose password. Nothing is looked up or
// worked out beyond that, because another program could fake it, and nothing here ever says that something is safe
const HIDDEN = /[\x00-\x1f\x7f-\xa0\u00ad\u034f\u061c\u115f\u1160\u1680\u17b4\u17b5\u180b-\u180f\u2000-\u200f\u2028-\u202f\u205f-\u206f\u2800\u3000\u3164\ud800-\udfff\ufe00-\ufe0f\ufeff\uffa0\ufff0-\uffff]/g;
const PAIR = /[\ud800-\udb3f\udb44-\udbff][\udc00-\udfff]/g;       // real letters and pictures of two halves. \udb40-\udb43 can't be seen
const NAMES = { "\n": "\\n", "\t": "\\t", "\r": "\\r" };
const hex = c => NAMES[c] ?? "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0");
// Everything that can't be seen, or turns text around, as what it is. With one of those in it a real backslash is doubled, so the two can't be mixed up
function plain(t, most) {
    let s = String(t ?? ""), out = "", at = 0; PAIR.lastIndex = 0;
    const odd = s.replace(PAIR, "").search(HIDDEN) >= 0, part = p => (odd ? p.replace(/\\/g, "\\\\") : p).replace(HIDDEN, hex);
    for (let m; (m = PAIR.exec(s)) !== null;) { out += part(s.slice(at, m.index)) + m[0]; at = m.index + m[0].length }
    out = (out + part(s.slice(at))).replace(/ {3,}/g, x => "\u2423".repeat(x.length));       // a long gap can't push the rest away
    return most && out.length > most ? out.slice(0, most) + " [cut here, " + (out.length - most) + " more characters]" : out;
}
const EXEC = "org.freedesktop.policykit.exec";
// Whole names, one by one: each was read in /usr/share/polkit-1/actions and does one small thing. Never a group or a pattern: the same groups have
// ones that open or erase a disk. Whatever isn't in here, or isn't sure, gets the careful words
const SMALL = [
    "org.freedesktop.udisks2.filesystem-mount",      // not a disk of the system: that's filesystem-mount-system
    "org.freedesktop.udisks2.eject-media",
    "org.freedesktop.login1.power-off", "org.freedesktop.login1.reboot", "org.freedesktop.login1.suspend", "org.freedesktop.login1.hibernate",
    "org.freedesktop.timedate1.set-timezone",
    "org.freedesktop.NetworkManager.wifi.scan"
];
// { title, text, command, warn, hidden }: polkit's own sentence, and what to think of
function words(message, action) {
    const m = String(message ?? ""), a = String(action ?? ""), command = a === EXEC || /^Authentication is (needed|required) to run\b/i.test(m), empty = m.trim() === "", small = !command && !empty && SMALL.includes(action);
    return {
        title: command ? "Run a command" : "An app needs your password",
        text: empty ? "It doesn't say what for" : plain(m, 6000), command: command,
        warn: command ? "It gets full control of the computer. If you didn't start this, press Cancel." : !small ? "This could get full control of the computer. If you didn't start it, press Cancel." : "If you didn't start this, press Cancel.",
        strong: !small,
        hidden: / \.\.\. /.test(m) || command && /\.\.\.|\u2026/.test(m) ? "Part of the command is hidden. You can't see all of what it does." : ""
    };
}
// what the box says while it's empty
function ask(prompt, who, me) {
    const p = plain(String(prompt ?? "").trim(), 120).replace(/\s*:$/, "");
    return p && !/^password( for .*)?$/i.test(p) ? p : !who ? "Password" : who === me ? "Your password" : who === "root" ? "The administrator's password" : "Password of " + plain(who, 40);
}
function secret(prompt) { return /^\s*(password|passphrase|pin)\b/i.test(prompt) || !String(prompt ?? "").trim() }
// PAM's own words, without the ones that say nothing new
function note(text) { const t = plain(String(text ?? "").trim(), 160); return /^(sorry|authentication failure)/i.test(t) ? "" : t }
function same(a, b) { return !!a && !!b && a.id === b.id && a.isGroup === b.isGroup }
function finger(text) { return /finger|fprint|swipe/i.test(text ?? "") }
