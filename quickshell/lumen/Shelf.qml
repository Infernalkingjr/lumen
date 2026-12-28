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
    function icon(url) {
        const e = name(url).split(".").pop().toLowerCase();
        return ({ pdf: "picture_as_pdf", mp4: "movie", mkv: "movie", webm: "movie", mov: "movie", mp3: "music_note", flac: "music_note", wav: "music_note", ogg: "music_note",
                  zip: "folder_zip", jar: "folder_zip", gz: "folder_zip", xz: "folder_zip", zst: "folder_zip", txt: "article", md: "article", py: "code", js: "code", qml: "code", html: "code", sh: "terminal" })[e]
            ?? (name(url).includes(".") ? "draft" : "folder");
    }
}
