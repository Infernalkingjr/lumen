.pragma library
// See ExtraRules.js for what goes in here
const LIST = [
    { id: "password", n: [401], name: "Password prompt", about: "When an app needs your password, the island asks, with all that polkit says about it", icon: "password", group: "system", kind: "service", file: "Password.qml", needs: "pkexec" },
    { id: "upnext", n: [106], name: "Up next from hum", about: "The queue on the music card, and the next songs when you hover the island. Needs the newer hum", icon: "queue_music", group: "music", kind: "core",
      opts: [{ key: "hover", name: "Also when hovering", type: "switch", start: true }] },
    { id: "heart", n: [108], name: "Like the song", about: "One key for hum's heart, and a heart on the music card. Once more takes it back. Needs the newer hum", icon: "favorite", group: "music", kind: "service", file: "Heart.qml",
      does: [{ id: "go", name: "Like the song", about: "Or takes it back", icon: "favorite" }], opts: [{ key: "key", name: "Shortcut", type: "key", start: "" }] }
];
