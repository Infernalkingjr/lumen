pragma Singleton
import QtQuick
import Quickshell

// Files dropped on the island, kept there until they're dragged somewhere. Only where they are is
// remembered: the files themselves are never moved or changed.
Singleton {
    id: root
    property var files: []          // file:// addresses
    function local(urls) { return Array.from(urls).map(String).filter(u => u.startsWith("file:///")) }
    function add(urls) { const l = local(urls); files = [...files.filter(f => !l.includes(f)), ...l].slice(-40); return l.length }
    function remove(url) { files = files.filter(f => f !== url) }
    function clear() { files = [] }
    function name(url) { try { return decodeURIComponent(url.replace(/\/$/, "").split("/").pop()) } catch (e) { return url.split("/").pop() } }
    function picture(url) { return /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(url) }
    // ---------- the extra "Work on dropped files" ----------
    function path(url) { try { return decodeURIComponent(url.slice(7)).replace(/\/$/, "") } catch (e) { return "" } }
    function url(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }
    readonly property var work: {
        if (!Extras.on("dropwork") || !files.length) return [];
        const all = r => files.every(f => r.test(name(f))), out = [], mb = Number(Extras.opt("dropwork", "mb"));
        if (all(/\.(zip|tar|tgz|tar\.\w+)$/i)) out.push({ id: "unzip", name: "Unzip", icon: "folder_open" }); else out.push({ id: "zip", name: "Zip", icon: "folder_zip" });
        if (all(/\.(png|jpe?g|webp|bmp|heic|avif|tiff?)$/i)) out.push({ id: "small", name: "Make smaller", icon: "photo_size_select_small" });
        if (files.length === 1 && all(/\.(mp4|mkv|webm|mov|m4v|avi)$/i)) out.push({ id: "gif", name: "GIF", icon: "gif_box" }, { id: "fit", name: "Fit " + mb + " MB", icon: "compress", more: [String(mb)] });
        if (files.length > 1 && all(/\.pdf$/i)) out.push({ id: "join", name: "Join", icon: "merge" });
        return out;
    }
    // what's made comes to the island in place of what it was made from. The files themselves stay where they are
    function make(w) { const was = files.slice(); Jobs.run([w.id, ...was.map(path), ...(w.more ?? [])], w.name, w.icon, made => { files = files.filter(f => !was.includes(f)); add(made.map(url)) }) }
    // an extra moved one
    function moved(from, to) { files = files.map(f => path(f) === from ? url(to) : f) }
    function icon(url) {
        const e = name(url).split(".").pop().toLowerCase();
        return ({ pdf: "picture_as_pdf", mp4: "movie", mkv: "movie", webm: "movie", mov: "movie", mp3: "music_note", flac: "music_note", wav: "music_note", ogg: "music_note",
                  zip: "folder_zip", jar: "folder_zip", gz: "folder_zip", xz: "folder_zip", zst: "folder_zip", txt: "article", md: "article", py: "code", js: "code", qml: "code", html: "code", sh: "terminal" })[e]
            ?? (name(url).includes(".") ? "draft" : "folder");
    }
}
