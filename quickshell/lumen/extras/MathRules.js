.pragma library
// Maths for the graph and the solver. A sum is read into a tree here, never run as code.
//   tree: { t: "num", r: [top, bottom] } · { t: "const", v, name } · { t: "var", name } · { t: "neg", a } · { t: "+ - * / ^", a, b } · { t: "fn", name, a }
// Fractions are kept exact, as [top, bottom]. Whatever gets too big for that is refused, not rounded.
const FUNCS = {
    sin: Math.sin, cos: Math.cos, tan: Math.tan, asin: Math.asin, acos: Math.acos, atan: Math.atan, arcsin: Math.asin, arccos: Math.acos, arctan: Math.atan, sinh: Math.sinh, cosh: Math.cosh, tanh: Math.tanh,
    sec: x => 1 / Math.cos(x), csc: x => 1 / Math.sin(x), cot: x => 1 / Math.tan(x),
    sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, ln: Math.log, log: Math.log10, exp: Math.exp, floor: Math.floor, ceil: Math.ceil, round: Math.round, sign: Math.sign
};
const NAMES = Object.keys(FUNCS).concat(["pi"]).sort((a, b) => b.length - a.length);
const SUPER = "⁰¹²³⁴⁵⁶⁷⁸⁹";
function fail(say) { throw { say: say } }

// ---------- fractions ----------
function gcd(a, b) { a = Math.abs(a); b = Math.abs(b); while (b) { const t = a % b; a = b; b = t } return a }
function lcm(a, b) { return whole(Math.abs(a / gcd(a, b) * b)) }
function whole(n) { if (!Number.isSafeInteger(n)) fail("The numbers get too big for this"); return n === 0 ? 0 : n }
function frac(n, d) { if (d === 0) fail("That divides by zero"); whole(n); whole(d); const g = gcd(n, d) || 1, s = d < 0 ? -1 : 1; return [whole(s * n / g), whole(s * d / g)] }
function add(a, b) { return frac(whole(whole(a[0] * b[1]) + whole(b[0] * a[1])), whole(a[1] * b[1])) }
function minus(a) { return [a[0] === 0 ? 0 : -a[0], a[1]] }
function sub(a, b) { return add(a, minus(b)) }
function mul(a, b) { return frac(whole(a[0] * b[0]), whole(a[1] * b[1])) }
function div(a, b) { if (b[0] === 0) fail("That divides by zero"); return frac(whole(a[0] * b[1]), whole(a[1] * b[0])) }
function pow(a, n) { let r = [1, 1]; const b = n < 0 ? div([1, 1], a) : a; if (Math.abs(n) > 60) fail("The numbers get too big for this"); if (a[0] === 0 && n === 0) fail("0 to the power of 0 isn't a number"); for (let i = 0; i < Math.abs(n); i++) r = mul(r, b); return r }
function same(a, b) { return a[0] === b[0] && a[1] === b[1] }
function text(r) { return (r[0] < 0 ? "−" : "") + Math.abs(r[0]) + (r[1] === 1 ? "" : "/" + r[1]) }
function near(v) { const s = Math.abs(v) >= 1e9 || v !== 0 && Math.abs(v) < 1e-4 ? v.toExponential(4) : String(+v.toFixed(4)); return s.replace("-", "−") }
// 19/12 → "19/12 = 1 7/12 ≈ 1.5833"
function whole_(r) {
    if (r[1] === 1) return text(r);
    const n = Math.abs(r[0]), w = Math.floor(n / r[1]), v = r[0] / r[1], exact = Math.abs(v * 10000 - Math.round(v * 10000)) < 1e-9;
    return text(r) + (w ? " = " + (r[0] < 0 ? "−" : "") + w + " " + n % r[1] + "/" + r[1] : "") + (exact ? " = " : " ≈ ") + near(v);
}

// ---------- reading ----------
function tokens(s) {
    s = String(s).slice(0, 300).toLowerCase().replace(/[×·∙]/g, "*").replace(/÷/g, "/").replace(/[−–—]/g, "-").replace(/π/g, "pi").replace(/√/g, "sqrt").replace(/\*\*/g, "^");
    s = s.replace(new RegExp("[" + SUPER + "]+", "g"), m => "^" + m.split("").map(c => SUPER.indexOf(c)).join(""));
    s = s.replace(/(^|[^\d.\w)])(\d+)\s+(\d+)\s*\/\s*(\d+)(?![\d.])/g, "$1($2+$3/$4)");       // 1 3/4
    const out = []; let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (/\s/.test(c)) { i++; continue }
        const n = /^(\d+\.?\d*|\.\d+)/.exec(s.slice(i));
        if (n) { out.push({ k: "num", v: n[1] }); i += n[1].length; continue }
        if (/[a-z]/.test(c)) {
            const f = NAMES.find(f => s.startsWith(f, i));
            if (f === "pi") out.push({ k: "const", v: "pi" }); else if (f) out.push({ k: "fn", v: f }); else out.push(c === "e" ? { k: "const", v: "e" } : { k: "var", v: c });
            i += f ? f.length : 1; continue;
        }
        if ("+-*/^()|=".includes(c)) { out.push({ k: c, v: c }); i++; continue }
        fail("“" + c + "” isn't something it knows");
    }
    return out;
}
function number(s) { const p = s.split("."), d = (p[1] || "").replace(/0+$/, ""); if ((p[0] + d).replace(/^0+/, "").length > 15) fail("That number is too long"); return frac(Number((p[0] || "0") + d), Math.pow(10, d.length)) }
function parse(s) {
    const l = Array.isArray(s) ? s : tokens(s); let i = 0, bars = 0, deep = 0;
    const at = k => i < l.length && l[i].k === k, take = k => { if (!at(k)) return false; i++; return true };
    const starts = () => i < l.length && (["var", "const", "fn", "("].includes(l[i].k) || (l[i].k === "|" && !bars));
    function sum() { if (++deep > 60) fail("Too many brackets"); let a = term(); while (at("+") || at("-")) { const t = l[i++].k; a = { t: t, a: a, b: term() } } deep--; return a }
    function term() {
        let a = unary();
        for (;;) {
            if (at("*") || at("/")) { const t = l[i++].k; a = { t: t, a: a, b: unary() } }
            else if (starts()) a = { t: "*", a: a, b: power() };
            else if (at("num")) fail("There's something missing before " + l[i].v);
            else return a;
        }
    }
    function unary() { let m = false; while (at("-") || at("+")) if (l[i++].k === "-") m = !m; const a = power(); return m ? { t: "neg", a: a } : a }
    function power() { const a = atom(); return take("^") ? { t: "^", a: a, b: unary() } : a }
    // what a function without brackets takes: sin 2x is sin(2x), but sin x cos x is two of them
    function bare() { let a = unary(); while (starts() && !at("fn")) a = { t: "*", a: a, b: power() }; return a }
    function atom() {
        if (i >= l.length) fail("It isn't finished yet");
        const t = l[i++];
        if (t.k === "num") return { t: "num", r: number(t.v) };
        if (t.k === "const") return { t: "const", name: t.v, v: t.v === "pi" ? Math.PI : Math.E };
        if (t.k === "var") return { t: "var", name: t.v };
        if (t.k === "(") { const was = bars; bars = 0; const a = sum(); bars = was; if (!take(")")) fail("A bracket is still open"); return a }
        if (t.k === "|") { bars++; const a = sum(); bars--; if (!take("|")) fail("A | is still open"); return { t: "fn", name: "abs", a: a } }
        if (t.k === "fn") {
            let p = null; if (take("^")) p = at("-") ? unary() : atom();
            const f = { t: "fn", name: t.v, a: null };
            if (p && p.t === "neg" && p.a.t === "num" && same(p.a.r, [1, 1]) && FUNCS["a" + t.v]) { f.name = "a" + t.v; p = null }     // sin^-1
            if (at("(")) f.a = atom(); else f.a = bare();
            return p ? { t: "^", a: f, b: p } : f;
        }
        fail(t.k === ")" ? "There's a ) too many" : t.k === "=" ? "There's an = too many" : "Something is missing before " + t.v);
    }
    if (!l.length) fail("");
    const a = sum(); if (i < l.length) fail(l[i].k === ")" ? "There's a ) too many" : l[i].k === "=" ? "There's an = too many" : "Can't read it from “" + l[i].v + "” on");
    return a;
}
function names(a, to) { to = to || []; if (!a) return to; if (a.t === "var" && !to.includes(a.name)) to.push(a.name); names(a.a, to); names(a.b, to); return to.sort() }
// a tree without letters as a fraction, or null when it can't be one
function exact(a) {
    if (a.t === "num") return a.r; if (a.t === "neg") { const r = exact(a.a); return r && minus(r) }
    if (a.t === "fn") return root(a); if (!["+", "-", "*", "/", "^"].includes(a.t)) return null;
    const x = exact(a.a), y = x && exact(a.b); if (!x || !y) return null;
    try { return a.t === "+" ? add(x, y) : a.t === "-" ? sub(x, y) : a.t === "*" ? mul(x, y) : a.t === "/" ? div(x, y) : y[1] === 1 ? pow(x, y[0]) : null } catch (e) { return null }
}

// ---------- for the graph ----------
// a tree → a function of x
function make(a) {
    if (a.t === "num") { const v = a.r[0] / a.r[1]; return () => v }
    if (a.t === "const") { const v = a.v; return () => v }
    if (a.t === "var") { if (a.name !== "x") fail("Only x can be the letter here, not " + a.name); return x => x }
    const f = make(a.a);
    if (a.t === "neg") return x => -f(x);
    if (a.t === "fn") { const g = FUNCS[a.name]; return x => g(f(x)) }
    if (a.t === "^") {
        const r = exact(a.b);
        if (r && r[1] % 2 === 1 && r[1] > 1) return x => { const v = f(x), p = Math.pow(Math.abs(v), r[0] / r[1]); return v < 0 && r[0] % 2 ? -p : p }       // the cube root of -8 is -2
        const g = make(a.b); return x => Math.pow(f(x), g(x));
    }
    const g = make(a.b);
    return a.t === "+" ? x => f(x) + g(x) : a.t === "-" ? x => f(x) - g(x) : a.t === "*" ? x => f(x) * g(x) : x => f(x) / g(x);
}
// "y = x^2", "f(x) = x^2" or "x^2"
function graph(s) { const f = make(parse(String(s).replace(/^\s*(y|f\s*\(\s*x\s*\))\s*=/i, ""))); f(0.5); return f }
// lines to draw between x0 and x1: [[[x, y], …], …]. A new one starts wherever the graph jumps
function lines(f, x0, x1, n, tall) {
    const out = []; let now = [], px = x0, py = f(x0); if (isFinite(py)) now.push([px, py]);
    const cut = () => { if (now.length > 1) out.push(now); now = [] };
    for (let i = 1; i <= n; i++) {
        const x = x0 + (x1 - x0) * i / n, y = f(x);
        if (!isFinite(y)) { if (isFinite(py) && now.length) { const e = edge(f, px, x); if (e !== null) now.push([e, f(e)]) } cut() }
        else {
            if (!isFinite(py)) { const e = edge(f, x, px); if (e !== null) now.push([e, f(e)]) }
            else if (Math.abs(y - py) > tall * 0.03 && jumps(f, px, py, x, y)) cut();
            now.push([x, y]);
        }
        px = x; py = y;
    }
    cut(); return out;
}
// the last x that still has a value, going from a (has one) to b (hasn't)
function edge(f, a, b) { for (let i = 0; i < 40; i++) { const m = (a + b) / 2; if (isFinite(f(m))) a = m; else b = m } return isFinite(f(a)) ? a : null }
function jumps(f, a, ya, b, yb) {
    const was = Math.abs(yb - ya);
    for (let i = 0; i < 26; i++) { const m = (a + b) / 2, y = f(m); if (!isFinite(y)) return true; if (Math.abs(y - ya) > Math.abs(yb - y)) { b = m; yb = y } else { a = m; ya = y } }
    return Math.abs(yb - ya) > was * 0.2;
}
// where it goes through zero
function zeros(f, x0, x1, n) {
    const out = []; let px = x0, py = f(x0);
    for (let i = 1; i <= n && out.length < 40; i++) {
        const x = x0 + (x1 - x0) * i / n, y = f(x);
        if (y === 0) out.push(x);
        else if (isFinite(y) && isFinite(py) && py !== 0 && (y < 0) !== (py < 0) && !jumps(f, px, py, x, y)) { let a = px, b = x; const s = py < 0; for (let k = 0; k < 60; k++) { const m = (a + b) / 2, v = f(m); if (v === 0) { a = b = m; break } if ((v < 0) === s) a = m; else b = m } out.push((a + b) / 2) }
        px = x; py = y;
    }
    return out.map(v => Math.abs(v) < (x1 - x0) * 1e-9 ? 0 : v);
}
// a step for the lines of the grid: 1, 2 or 5 and noughts
function tick(range, many) { const r = range / many, p = Math.pow(10, Math.floor(Math.log10(r))), m = r / p; return (m < 1.5 ? 1 : m < 3.5 ? 2 : m < 7.5 ? 5 : 10) * p }

// ---------- polynomials ----------
// { "": number without a letter, x, xx, xy, … }: each a fraction
function polyAdd(p, q, by) { const o = Object.assign({}, p); for (const k in q) { const v = add(o[k] || [0, 1], mul(q[k], by || [1, 1])); if (v[0] === 0) delete o[k]; else o[k] = v } return o }
function polyMul(p, q) { let o = {}; for (const a in p) for (const b in q) { const k = (a + b).split("").sort().join(""); if (k.length > 12) fail("The powers are too high for this"); o = polyAdd(o, { [k]: mul(p[a], q[b]) }) } return o }
function degree(p) { return Math.max(0, ...Object.keys(p).map(k => k.length)) }
function poly(a) {
    if (a.t === "num") return a.r[0] === 0 ? {} : { "": a.r };
    if (a.t === "var") return { [a.name]: [1, 1] };
    if (a.t === "neg") return polyAdd({}, poly(a.a), [-1, 1]);
    if (a.t === "const") fail("It can't do steps with " + (a.name === "pi" ? "π" : "e"));
    if (a.t === "fn") { const r = root(a); if (r) return r[0] === 0 ? {} : { "": r }; fail("It can't do steps with " + (a.name === "sqrt" ? "roots" : a.name)) }
    const p = poly(a.a), q = poly(a.b);
    if (a.t === "+") return polyAdd(p, q); if (a.t === "-") return polyAdd(p, q, [-1, 1]); if (a.t === "*") return polyMul(p, q);
    if (a.t === "/") { if (degree(q)) fail("It can't do letters under a fraction line"); if (!q[""]) fail("That divides by zero"); return polyAdd({}, p, div([1, 1], q[""])) }
    if (degree(q)) fail("It can't do letters in a power");
    const n = q[""] || [0, 1]; if (n[1] !== 1) fail("It can't do powers that are fractions");
    if (!degree(p)) { const v = pow(p[""] || [0, 1], n[0]); return v[0] === 0 ? {} : { "": v } }
    if (n[0] < 0) fail("It can't do letters under a fraction line"); if (n[0] > 12) fail("The powers are too high for this");
    let o = { "": [1, 1] }; for (let i = 0; i < n[0]; i++) o = polyMul(o, p); return o;
}
// √ of a square, exactly. Otherwise null
function root(a) { if (a.name !== "sqrt") return null; const r = exact(a.a); if (!r || r[0] < 0) return null; const n = Math.round(Math.sqrt(r[0])), d = Math.round(Math.sqrt(r[1])); return n * n === r[0] && d * d === r[1] ? [n, d] : null }
function letters(k) { return k.replace(/(.)\1*/g, m => m[0] + (m.length > 1 ? sup(m.length) : "")) }
function sup(n) { return (n < 0 ? "⁻" : "") + String(Math.abs(n)).split("").map(c => SUPER[c]).join("") }
function part(r, k) { const n = Math.abs(r[0]); return k === "" ? text([n, r[1]]) : (n === 1 && r[1] === 1 ? "" : r[1] === 1 ? String(n) : "(" + n + "/" + r[1] + ")") + letters(k) }
function show(p) {
    const l = Object.keys(p).sort((a, b) => b.length - a.length || (a < b ? -1 : 1)); if (!l.length) return "0";
    return l.map((k, i) => (p[k][0] < 0 ? (i ? " − " : "−") : i ? " + " : "") + part(p[k], k)).join("");
}
// a tree as text, the way it was typed
const RANK = { "+": 1, "-": 1, "*": 2, "/": 2, neg: 2, "^": 4 };
function int(a) { return a.t === "num" && a.r[1] === 1 || a.t === "neg" && a.a.t === "num" && a.a.r[1] === 1 }
function write(a, on) {
    if (a.t === "num") return on > 2 && a.r[1] > 1 || on > 1 && a.r[0] < 0 ? "(" + text(a.r) + ")" : text(a.r);
    if (a.t === "var") return a.name; if (a.t === "const") return a.name === "pi" ? "π" : "e";
    if (a.t === "fn") return a.name === "abs" ? "|" + write(a.a, 0) + "|" : a.name + "(" + write(a.a, 0) + ")";
    const r = RANK[a.t]; let s;
    if (a.t === "neg") s = "−" + write(a.a, 3);
    else if (a.t === "^") { const e = exact(a.b); s = write(a.a, 5) + (e && e[1] === 1 ? sup(e[0]) : "^" + write(a.b, 5)) }
    else if (a.t === "*") { const tight = a.a.t === "num" && ["var", "^", "fn", "const"].includes(a.b.t) && !(a.b.t === "^" && a.b.a.t === "num") || a.b.t === "+" || a.b.t === "-" || a.a.t === "var" && a.b.t === "var"; s = write(a.a, tight ? 3 : 2) + (tight ? "" : " × ") + write(a.b, 3) }
    else if (a.t === "/") s = int(a.a) && int(a.b) ? write(a.a, 0) + "/" + write(a.b, 3) : write(a.a, 3) + " ÷ " + write(a.b, 3);
    else s = write(a.a, 1) + (a.t === "+" ? " + " : " − ") + write(a.b, 2);
    return on > r || on > 1 && s[0] === "−" ? "(" + s + ")" : s;
}

// ---------- the solver ----------
// { read, steps: [{ say, math }], answer: [text], check: text } or { error }. The answer is put back into what was typed, and is only given when it fits
function solve(s) {
    try {
        const l = String(s).split(/[,;\n]|\band\b/i).map(x => x.trim()).filter(x => x); if (!l.length) return null;
        const eq = l.map(x => { const p = x.split("="); if (p.length > 2) fail("There's an = too many"); return p.map(parse) });
        if (eq.every(e => e.length === 1)) { if (l.length > 1) fail("One sum at a time"); return sums(eq[0][0]) }
        if (eq.some(e => e.length === 1)) fail("Every equation needs an =");
        const vars = names({ t: "+", a: eq.reduce((a, e) => ({ t: "+", a: a, b: { t: "+", a: e[0], b: e[1] } }), { t: "num", r: [0, 1] }) });
        const read = eq.map(e => write(e[0], 0) + " = " + write(e[1], 0));
        if (vars.length === 0) { const a = poly(eq[0][0])[""] || [0, 1], b = poly(eq[0][1])[""] || [0, 1]; if (eq.length > 1) fail("There's no letter in it"); return { read: read, steps: [{ say: "Both sides", math: text(a) + (same(a, b) ? " = " : " ≠ ") + text(b) }], answer: [same(a, b) ? "That's right" : "That isn't right"], check: "" } }
        if (eq.length === 1) { if (vars.length > 1) fail(vars.length + " letters need " + vars.length + " equations. Put a comma between them"); return one(eq[0], vars[0], read) }
        if (vars.length === 1) fail("That's " + eq.length + " equations for one letter. One is enough");
        if (eq.length !== 2 || vars.length !== 2) fail("It can only do two equations with two letters");
        return two(eq, vars, read);
    } catch (e) { if (e && e.say !== undefined) return e.say ? { error: e.say } : null; return { error: "It can't do this one" } }
}
function put(a, at) {       // the tree's value with numbers for its letters
    if (a.t === "var") return at[a.name]; if (a.t === "num") return a.r; if (a.t === "neg") return minus(put(a.a, at));
    if (a.t === "fn") { const r = root(a); if (!r) fail("It can't do this one"); return r }
    const x = put(a.a, at), y = put(a.b, at);
    if (a.t === "^" && y[1] !== 1) fail("It can't do this one");
    return a.t === "+" ? add(x, y) : a.t === "-" ? sub(x, y) : a.t === "*" ? mul(x, y) : a.t === "/" ? div(x, y) : pow(x, y[0]);
}
function fits(eq, at) { for (const e of eq) if (!same(put(e[0], at), put(e[1], at))) fail("It got something that doesn't fit, so it won't show it") }
function plain(s) { return s.replace(/[ ()×]/g, "") }
function bottoms() { let m = 1; for (const p of arguments) for (const k in p) m = lcm(m, p[k][1]); return m }
function take(r, k) { return r[0] < 0 ? "Add " + part(r, k) + " to both sides" : "Take " + part(r, k) + " away from both sides" }
function one(e, v, read) {
    let L = poly(e[0]), R = poly(e[1]); const steps = [], line = say => steps.push({ say: say, math: show(L) + " = " + show(R) });
    if (plain(show(L) + "=" + show(R)) !== plain(write(e[0], 0) + "=" + write(e[1], 0))) line("Open the brackets and put together what's alike");
    const all = polyAdd(L, R, [-1, 1]), deg = degree(all);
    if (deg > 2) fail("It can only do equations up to " + v + "². This one has " + v + sup(deg));
    if (deg === 2) return square(e, v, read, steps, all);
    const m = bottoms(L, R); if (m > 1) { L = polyAdd({}, L, [m, 1]); R = polyAdd({}, R, [m, 1]); line("Multiply both sides by " + m + ", so the fractions go away") }
    for (const k of Object.keys(L).filter(k => k.length > 1)) { const r = L[k]; L = polyAdd(L, { [k]: r }, [-1, 1]); R = polyAdd(R, { [k]: r }, [-1, 1]); line(take(r, k)) }
    if (R[v] && !L[v]) { const t = L; L = R; R = t; line("Turn it around, so " + v + " is on the left") }
    if (R[v]) { const r = R[v]; L = polyAdd(L, { [v]: r }, [-1, 1]); R = polyAdd(R, { [v]: r }, [-1, 1]); line(take(r, v)) }
    if (!L[v]) { const yes = same(L[""] || [0, 1], R[""] || [0, 1]); return { read: read, steps: steps, answer: [yes ? "Every number works" : "No number works"], check: v + " is gone, and what's left is " + (yes ? "always" : "never") + " true" } }
    if (L[""]) { const r = L[""]; L = polyAdd(L, { "": r }, [-1, 1]); R = polyAdd(R, { "": r }, [-1, 1]); line(take(r, "")) }
    const c = L[v]; if (!same(c, [1, 1])) { L = { [v]: [1, 1] }; R = polyAdd({}, R, div([1, 1], c)); line(same(c, [-1, 1]) ? "Multiply both sides by −1" : "Divide both sides by " + text(c)) }
    const x = R[""] || [0, 1]; fits([e], { [v]: x });
    return { read: read, steps: steps, answer: [v + " = " + whole_(x)], check: "Put in " + text(x) + ": both sides are " + text(put(e[0], { [v]: x })) };
}
function square(e, v, read, steps, p) {
    const vv = v + v, line = say => steps.push({ say: say, math: show(p) + " = 0" });
    if (Object.keys(poly(e[1])).length) line("Put everything on one side");
    const m = bottoms(p); if (m > 1) { p = polyAdd({}, p, [m, 1]); line("Multiply both sides by " + m + ", so the fractions go away") }
    let g = 0; for (const k in p) g = gcd(g, p[k][0]); if (p[vv][0] < 0) g = -g;
    if (g !== 1) { p = polyAdd({}, p, [1, g]); line(g === -1 ? "Multiply both sides by −1" : "Divide both sides by " + text([g, 1])) }
    const a = p[vv][0], b = (p[v] || [0])[0], c = (p[""] || [0])[0], n = x => x < 0 ? "(" + text([x, 1]) + ")" : String(x);
    const D = whole(whole(b * b) - whole(4 * whole(a * c)));
    steps.push({ say: "Look at a, b and c in a" + v + "² + b" + v + " + c", math: "a = " + text([a, 1]) + ",  b = " + text([b, 1]) + ",  c = " + text([c, 1]) });
    steps.push({ say: "Work out b² − 4ac", math: n(b) + "² − 4 × " + n(a) + " × " + n(c) + " = " + text([D, 1]) });
    if (D < 0) return { read: read, steps: steps, answer: ["No real number works"], check: "b² − 4ac is below zero, and there's no real root of that" };
    const r = Math.round(Math.sqrt(D));
    if (r * r === D) {
        const x = [frac(-b - r, 2 * a), frac(-b + r, 2 * a)], f = q => q[0] === 0 ? v : "(" + (q[1] === 1 ? "" : q[1]) + v + (q[0] < 0 ? " + " : " − ") + Math.abs(q[0]) + ")";
        steps.push({ say: D ? "That's " + r + "², so it can be taken apart" : "Zero, so there's only one answer", math: (same(x[0], x[1]) ? f(x[0]) + "²" : f(x[0]) + f(x[1])) + " = 0" });
        if (D) steps.push({ say: "One of the two has to be zero", math: x.map(q => (q[1] === 1 ? "" : q[1]) + v + " = " + text([q[0], 1])).join("   or   ") });
        const l = D ? x : [x[0]]; for (const q of l) fits([e], { [v]: q });
        return { read: read, steps: steps, answer: l.map(q => v + " = " + whole_(q)), check: "Put in " + l.map(q => text(q) + ": both sides are " + text(put(e[0], { [v]: q }))).join(".  ") };
    }
    // √D as s√k
    let s = 1, k = D; for (let i = 2; i * i <= k && i < 100000; i++) while (k % (i * i) === 0) { k /= i * i; s *= i }
    steps.push({ say: "Use the formula " + v + " = (−b ± √(b² − 4ac)) ÷ 2a", math: v + " = (" + text([b === 0 ? 0 : -b, 1]) + " ± √" + D + ") ÷ " + n(2 * a) });
    if (s > 1) steps.push({ say: "Take what's square out of the root", math: "√" + D + " = " + s + "√" + k });
    const h = gcd(gcd(b, s), 2 * a), B = b === 0 ? 0 : -b / h, S = s / h, A = 2 * a / h, rt = (S === 1 ? "" : S) + "√" + k;
    const form = sign => { const top = B ? text([B, 1]) + " " + sign + " " + rt : (sign === "+" ? "" : "−") + rt; return A === 1 ? top : B ? "(" + top + ")/" + A : top + "/" + A };
    const val = [(-b - Math.sqrt(D)) / (2 * a), (-b + Math.sqrt(D)) / (2 * a)], f = make(rename(e[0], v)), z = make(rename(e[1], v));
    for (const x of val) if (!(Math.abs(f(x) - z(x)) <= 1e-7 * Math.max(1, Math.abs(f(x)), a * x * x, Math.abs(b * x), Math.abs(c)))) fail("It got something that doesn't fit, so it won't show it");
    return { read: read, steps: steps, answer: [v + " = " + form("−") + " ≈ " + near(val[0]), v + " = " + form("+") + " ≈ " + near(val[1])], check: "Both were put back in, and both sides come out the same" };
}
function rename(a, v) { return a.t === "var" ? { t: "var", name: a.name === v ? "x" : a.name } : Object.assign({}, a, a.a ? { a: rename(a.a, v) } : {}, a.b ? { b: rename(a.b, v) } : {}) }
function two(eq, vars, read) {
    const [x, y] = vars, steps = []; let tidy = false;
    const row = eq.map(e => {
        let p = polyAdd(poly(e[0]), poly(e[1]), [-1, 1]); if (degree(p) > 1) fail("It can only do two equations without powers");
        p = polyAdd({}, p, [bottoms(p), 1]); let g = 0; for (const k in p) g = gcd(g, p[k][0]); if (g > 1) p = polyAdd({}, p, [1, g]);
        const r = { [x]: (p[x] || [0])[0], [y]: (p[y] || [0])[0], c: p[""] ? -p[""][0] : 0 }; if (r[x] < 0 || r[x] === 0 && r[y] < 0) for (const k in r) r[k] = r[k] ? -r[k] : 0;
        if (plain(line(r)) !== plain(write(e[0], 0) + "=" + write(e[1], 0))) tidy = true; return r;
    });
    function line(r) { const p = {}; if (r[x]) p[x] = [r[x], 1]; if (r[y]) p[y] = [r[y], 1]; return show(p) + " = " + text([r.c, 1]) }
    if (tidy) steps.push({ say: "Tidy up: the letters on the left, no fractions", math: line(row[0]) + "\n" + line(row[1]) });
    const none = { read: read, steps: steps, answer: ["No numbers work"], check: "The two say different things" }, all = { read: read, steps: steps, answer: ["Infinitely many numbers work"], check: "Both equations say the same" };
    for (const r of row) if (!r[x] && !r[y]) { if (r.c) return none; fail("One of the two says nothing about " + x + " or " + y) }
    // the letter that goes away: one that's missing somewhere already, or the one that takes the smallest numbers
    const at = {}, name = i => i ? "the second" : "the first"; let gone = y, first = x, from = -1;
    for (const [a, b] of [[y, x], [x, y]]) for (const i of [0, 1]) if (from < 0 && row[i][a] === 0) { gone = a; first = b; from = i }
    let got;
    if (from >= 0) {
        if (row[1 - from][gone] === 0) { if (!same(frac(row[0].c, row[0][first]), frac(row[1].c, row[1][first]))) return none; fail("Nothing here says what " + gone + " is") }
        got = { k: row[from][first], c: row[from].c }; steps.push({ say: "Only " + first + " is in " + name(from) + " one", math: line(row[from]) });
    } else {
        if (lcm(row[0][x], row[1][x]) < lcm(row[0][y], row[1][y])) { gone = x; first = y }
        const m = lcm(row[0][gone], row[1][gone]), by = row.map(r => Math.abs(m / r[gone])), big = row.map((r, i) => { const o = {}; for (const k in r) o[k] = whole(r[k] * by[i]); return o });
        if (by.some(b => b > 1)) steps.push({ say: "Multiply " + by.map((b, i) => b > 1 ? name(i) + " one by " + b : "").filter(t => t).join(", and ") + ", so both have " + (m === 1 ? "" : m) + gone, math: line(big[0]) + "\n" + line(big[1]) });
        const plus = big[0][gone] === -big[1][gone], t = plus ? 1 : -1; got = { k: whole(big[0][first] + t * big[1][first]), c: whole(big[0].c + t * big[1].c) };
        steps.push({ say: plus ? "Add them up, and " + gone + " is gone" : "Take the second away from the first, and " + gone + " is gone", math: got.k ? show({ [first]: [got.k, 1] }) + " = " + text([got.c, 1]) : "0 = " + text([got.c, 1]) });
        if (!got.k) return got.c ? none : all;
    }
    at[first] = frac(got.c, got.k); if (got.k !== 1) steps.push({ say: got.k === -1 ? "Multiply both sides by −1" : "Divide both sides by " + text([got.k, 1]), math: first + " = " + text(at[first]) });
    const i = from >= 0 ? 1 - from : Math.abs(row[1][gone]) < Math.abs(row[0][gone]) ? 1 : 0, r = row[i], known = mul([r[first], 1], at[first]), rest = sub([r.c, 1], known);
    const k = { [gone]: [r[gone], 1] }; if (known[0]) k[""] = known;
    steps.push({ say: "Put " + first + " = " + text(at[first]) + " into " + name(i) + " one", math: show(k) + " = " + text([r.c, 1]) });
    at[gone] = div(rest, [r[gone], 1]); steps.push({ say: "And solve that for " + gone, math: gone + " = " + text(at[gone]) });
    fits(eq, at);
    return { read: read, steps: steps, answer: vars.map(v => v + " = " + whole_(at[v])), check: "Put both in: " + eq.map(e => text(put(e[0], at)) + " = " + text(put(e[1], at))).join(",  ") };
}
// a sum with fractions, one step at a time. With letters: only put together
function sums(a) {
    if (names(a).length) { const p = poly(a), s = show(p); return { read: [write(a, 0)], steps: [{ say: "Open the brackets and put together what's alike", math: s }], answer: [s], check: "There's no = in it, so there's nothing to solve" } }
    if (irrational(a)) { const v = make(a)(0); if (!isFinite(v)) fail("There's no number for that"); return { read: [write(a, 0)], steps: [], answer: ["≈ " + near(v)], check: "Only an answer: it has no steps for roots and functions" } }
    const read = [write(a, 0)], steps = []; let t = settle(a);
    if (t.t !== "num" && write(t, 0) !== read[0]) steps.push({ say: "Make the fractions as small as they get", math: write(t, 0) });
    for (let i = 0; t.t !== "num"; i++) { if (i > 40) fail("That's too long for this"); const step = {}; t = work(t, step); steps.push({ say: step.say, math: step.math }); if (t.t !== "num") steps.push({ say: "What's left", math: write(t, 0) }) }
    // the same thing, worked out in one go
    const v = exact(a); if (!v || !same(v, t.r)) fail("It got something that doesn't fit, so it won't show it");
    if (!steps.length && a.t === "/") steps.push({ say: "Divide top and bottom by the same number", math: write(a, 0) + " = " + text(t.r) });
    return { read: read, steps: steps, answer: [whole_(t.r)], check: "" };
}
function irrational(a) { if (!a) return false; if (a.t === "const" || a.t === "fn" && !root(a)) return true; if (a.t === "^") { const r = exact(a.b); if (r && r[1] !== 1) return true } return irrational(a.a) || irrational(a.b) }
// 3/4 is one number here, not a division
function settle(a) {
    if (a.t === "num") return a; if (a.t === "fn") return { t: "num", r: root(a) };
    const x = settle(a.a), y = a.b ? settle(a.b) : null;
    if (a.t === "neg") return x.t === "num" ? { t: "num", r: minus(x.r) } : { t: "neg", a: x };
    if (a.t === "/" && int(a.a) && int(a.b)) return { t: "num", r: div(x.r, y.r) };
    return { t: a.t, a: x, b: y };
}
function work(a, out) {
    if (a.t === "neg") return a.a.t === "num" ? { t: "num", r: minus(a.a.r) } : settle({ t: "neg", a: work(a.a, out) });
    if (a.a.t !== "num") return { t: a.t, a: work(a.a, out), b: a.b };
    if (a.b.t !== "num") return { t: a.t, a: a.a, b: work(a.b, out) };
    const x = a.a.r, y = a.b.r, w = write(a, 0), n = r => r[0] < 0 ? "(" + text(r) + ")" : text(r), up = (t, b) => text([t, 1]) + "/" + b; let r;
    if (a.t === "+" || a.t === "-") {
        r = a.t === "+" ? add(x, y) : sub(x, y); const s = a.t === "+" ? " + " : " − ", m = lcm(x[1], y[1]), p = whole(x[0] * (m / x[1])), q = whole(y[0] * (m / y[1])), sum = whole(a.t === "+" ? p + q : p - q);
        if (m === 1) { out.say = a.t === "+" ? "Add" : "Take away"; out.math = w + " = " + text(r) }
        else { out.say = x[1] === y[1] ? "The bottoms are the same, so only the tops count" : "Make the bottoms the same: " + m; out.math = (x[1] === y[1] ? w : up(p, m) + s + (q < 0 ? "(" + up(q, m) + ")" : up(q, m))) + " = " + up(sum, m) + (r[1] === m ? "" : " = " + text(r)) }
    } else if (a.t === "*") {
        r = mul(x, y); const t = whole(x[0] * y[0]), b = whole(x[1] * y[1]); out.say = b === 1 ? "Multiply" : "Top times top, bottom times bottom"; out.math = w + " = " + (b === 1 ? text(r) : up(t, b) + (r[1] === b ? "" : " = " + text(r)));
    } else if (a.t === "/") {
        r = div(x, y); const o = frac(y[1], y[0]);
        if (y[1] === 1 && x[1] === 1) { out.say = "Divide"; out.math = w + " = " + text(r) } else { out.say = "Dividing by a fraction is multiplying by it turned over"; out.math = w + " = " + n(x) + " × " + n(o) + " = " + text(r) }
    } else { r = pow(x, y[0]); out.say = "Work out the power"; out.math = w + " = " + text(r) }
    return { t: "num", r: r };
}
