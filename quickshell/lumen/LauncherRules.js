.pragma library
// How the launcher's list takes answers that arrive late, so Enter never means something else than what was picked.

// What makes a row the same one after its texts changed
function key(r) { const d = r.data; return r.kind + " " + (d.id ?? d.address ?? d.file ?? d.path ?? d.unit ?? d.text ?? d.name) }

// New rows for the words already typed: the ones on screen keep their places, the rest go below them.
function settle(old, found) {
    const left = new Map();
    for (const r of found) { const k = key(r); if (left.has(k)) left.get(k).push(r); else left.set(k, [r]) }
    const kept = old.map(r => left.get(key(r))?.shift()).filter(r => r), had = new Set(kept);
    return kept.concat(found.filter(r => !had.has(r)));
}

// Where the highlight goes: with its row. If that's gone, nowhere (-1), or with `stay` to the row that took its place.
function follow(old, at, now, stay) {
    if (!old.length) return now.length ? 0 : -1;
    if (at < 0 || at >= old.length) return -1;
    const k = key(old[at]), i = now.findIndex(r => key(r) === k);
    return i >= 0 ? i : stay ? Math.min(at, now.length - 1) : -1;
}
