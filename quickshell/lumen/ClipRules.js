.pragma library
// What stays out of the clipboard history: login codes, keys, and anything copied
// while a password manager is the window in use. (Copies the password manager marks
// itself never get this far, see `lumen-do clip-line`.)

const MANAGERS = /bitwarden|1password|keepass|keeweb|proton ?pass|enpass|dashlane|lastpass|nordpass|roboform|seahorse|kwallet|gnome\.world\.secrets|authenticator|authy|ente\.?auth|\baegis\b|yubi(co|key)|otpclient/i;
const KEYS = /^(otpauth(-migration)?:\/\/|gh[opsur]_|github_pat_|glpat-|sk-|sk_live_|rk_live_|xox[abeoprs]-|AKIA[0-9A-Z]{16}|AIza[\w-]{30}|ya29\.|npm_\w{30}|AGE-SECRET-KEY-|eyJ[\w-]+\.eyJ)|-----BEGIN [A-Z ]*PRIVATE KEY/;

function secret(text, app, title) {
    const t = text.trim();
    if (/^(?:\d{6,8}|\d{3}[ -]\d{3}|\d{4}[ -]\d{4}|G-\d{6})$/.test(t)) return true;
    return KEYS.test(t) || MANAGERS.test(app || "") || MANAGERS.test(title || "");
}
