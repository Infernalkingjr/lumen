.pragma library
// See ExtraRules.js for what goes in here
const LANGS = ["English", "Spanish", "French", "German", "Korean", "Japanese", "Chinese", "Arabic", "Portuguese", "Russian"].map(l => ({ v: l, name: l }));
const LIST = [
    // ---------- screenshots and video ----------
    { id: "replay", n: [360], name: "Save the last seconds", about: "Always remembers a bit. Save it from the launcher, the action button or its sign on the island", icon: "replay", group: "shots", kind: "service", file: "Replay.qml", needs: "gpu-screen-recorder",
      does: [{ id: "save", name: "Save the last seconds", about: "In Videos/Replays", icon: "replay" }],
      opts: [{ key: "long", name: "How long", type: "choice", start: 30, options: [15, 30, 60, 120, 300].map(n => ({ v: n, name: n < 60 ? n + " s" : n / 60 + " min" })) },
             { key: "sound", name: "Sound", type: "choice", start: "sound", options: [{ v: "sound", name: "Computer" }, { v: "mic", name: "With microphone" }, { v: "silent", name: "None" }] },
             { key: "fps", name: "Frames a second", type: "choice", start: 60, options: [{ v: 30, name: "30" }, { v: 60, name: "60" }] }] },
    { id: "clipedit", n: [366, 367, 358], name: "Cut a video after recording", about: "Trim it, make it small enough to send, or turn it into a GIF. The recording stays", icon: "content_cut", group: "shots", kind: "service", file: "ClipEdit.qml", needs: "ffmpeg",
      does: [{ id: "last", name: "Cut the last recording", about: "Trim, make small, GIF", icon: "content_cut" }],
      opts: [{ key: "ask", name: "Offer it after each", type: "switch", start: true }] },
    { id: "pinshot", n: [353], name: "Pin a screenshot", about: "A part of the screen that stays on top. Drag it, scroll to size it, right-click puts it away", icon: "keep", group: "shots", kind: "service", file: "ShotPins.qml",
      does: [{ id: "new", name: "Pin a part of the screen", about: "It stays on top", icon: "keep" }, { id: "clear", name: "Take the pins off", about: "", icon: "keep_off" }] },
    { id: "shotframe", n: [357], name: "A frame around screenshots", about: "A button in the screenshot tools that puts your theme's colours behind it", icon: "filter_frames", group: "shots", kind: "core", needs: "magick",
      opts: [{ key: "colours", name: "Colours", type: "choice", start: "accent", options: [{ v: "accent", name: "Accent" }, { v: "calm", name: "Calm" }, { v: "light", name: "Light" }] }, { key: "pad", name: "Space around it", type: "choice", start: 6, options: [{ v: 3, name: "Thin" }, { v: 6, name: "Normal" }, { v: 10, name: "Wide" }] }] },
    { id: "showkeys", n: [361, 362], name: "Keys and clicks while recording", about: "Shortcuts like Ctrl+C, never what you type, unless you pick that", icon: "keyboard", group: "shots", kind: "service", file: "ShowKeys.qml",
      opts: [{ key: "clicks", name: "Clicks", type: "switch", start: true }, { key: "keys", name: "Shortcuts", type: "switch", start: true }, { key: "all", name: "Everything typed, passwords too", type: "switch", start: false }] },
    { id: "livedraw", n: [364, 365], name: "Draw on the screen", about: "While everything keeps moving. And a laser pointer that lets clicks through", icon: "draw", group: "shots", kind: "service", file: "LiveDraw.qml",
      does: [{ id: "draw", name: "Draw on the screen", about: "Escape stops", icon: "draw" }, { id: "laser", name: "Laser pointer", about: "Again turns it off", icon: "flare" }] },
    { id: "measure", n: [355], name: "Measure pixels", about: "Drag between two points and see how far it is", icon: "straighten", group: "shots", kind: "service", file: "Measure.qml",
      does: [{ id: "start", name: "Measure pixels", about: "Drag. Enter copies it", icon: "straighten" }] },
    // ---------- files ----------
    { id: "dropwork", n: [40, 41, 42, 44], name: "Work on dropped files", about: "Drop files on the island: zip, unzip, smaller pictures, a GIF, one PDF. The old ones stay", icon: "inbox", group: "files", kind: "core",
      opts: [{ key: "mb", name: "Fit videos in", type: "choice", start: 10, options: [8, 10, 25, 50].map(n => ({ v: n, name: n + " MB" })) }] },
    { id: "usb", n: [48], name: "USB sticks", about: "On the island while one is in: how full it is, open it, eject it", icon: "usb", group: "files", kind: "service", file: "UsbSticks.qml", needs: "udisksctl" },
    { id: "downsort", n: [37], name: "Downloads sort themselves", about: "New ones go into folders by kind after two minutes. It says what it moved, and can undo it", icon: "drive_file_move", group: "files", kind: "service", file: "SortDownloads.qml",
      does: [{ id: "now", name: "Sort all downloads now", about: "Old ones too", icon: "drive_file_move" }, { id: "undo", name: "Undo the last sorting", about: "", icon: "undo" }] },
    { id: "downshow", n: [36], name: "Finished downloads on the island", about: "Point at the island and drag it to where you need it", icon: "download_done", group: "files", kind: "service", file: "NewDownloads.qml",
      opts: [{ key: "stay", name: "Stays there for", type: "choice", start: 10, options: [{ v: 2, name: "2 min" }, { v: 10, name: "10 min" }, { v: 60, name: "1 hour" }, { v: 0, name: "Until cleared" }] }] },
    // ---------- system ----------
    { id: "procs", n: [402], name: "What's running", about: "Search it, see what's heavy, end your own", icon: "list_alt", group: "system", kind: "tool", file: "ProcList.qml" },
    { id: "diskmap", n: [404], name: "What takes space", about: "Folders by size. It only looks", icon: "data_usage", group: "system", kind: "tool", file: "DiskMap.qml" },
    { id: "netapps", n: [416], name: "What uses the internet", about: "Each app, right now. Calls and some video can't be told apart", icon: "swap_vert", group: "system", kind: "tool", file: "NetApps.qml", needs: "ss" },
    { id: "speedtest", n: [415], name: "Speed test", about: "How fast the internet is. Only when you press it, and it uses some data", icon: "speed", group: "system", kind: "tool", file: "SpeedTest.qml" },
    { id: "startups", n: [421, 422], name: "What starts by itself", about: "Apps that open when you log in, and your own services", icon: "rocket_launch", group: "system", kind: "tool", file: "Startups.qml" },
    { id: "bathealth", n: [420], name: "Battery health over time", about: "Writes down once a day how much the battery still holds", icon: "monitor_heart", group: "system", kind: "service", file: "BatteryHealth.qml",
      does: [{ id: "show", name: "Battery health", about: "How it changed", icon: "monitor_heart" }] },
    { id: "wifiqr", n: [412], name: "Wi-Fi as a QR code", about: "A button on the Wi-Fi page. Anyone who scans it gets the password", icon: "qr_code_2", group: "system", kind: "core", needs: "qrencode" },
    { id: "hotspot", n: [413], name: "Hotspot switch", about: "On the Wi-Fi page. Most cards leave the Wi-Fi they're on for it", icon: "wifi_tethering", group: "system", kind: "core", needs: "nmcli",
      opts: [{ key: "name", name: "Its name", type: "text", start: "Lumen", max: 32 }] },
    { id: "vpn", n: [414], name: "VPN switches", about: "The VPNs you've set up, on the Wi-Fi page", icon: "vpn_lock", group: "system", kind: "core", needs: "nmcli" },
    { id: "outbright", n: [409], name: "Brightness of outside screens", about: "Sliders in Settings, Screens. The screen has to allow it", icon: "brightness_medium", group: "system", kind: "core", needs: "ddcutil" },
    { id: "saturation", n: [410], name: "Colour strength", about: "Stronger or greyer colours on the whole screen", icon: "invert_colors", group: "system", kind: "service", file: "Saturation.qml",
      opts: [{ key: "much", name: "How strong", type: "choice", start: 1.3, options: [{ v: 0, name: "Grey" }, { v: 0.6, name: "Soft" }, { v: 1.3, name: "Strong" }, { v: 1.6, name: "Very strong" }] }] },
    // ---------- AI, with the assistant Ask uses, and only after a press ----------
    { id: "seltext", n: [430, 431, 445], name: "Ask about selected text", about: "Select something, open this: sum it up, explain it, or check your English", icon: "select", group: "smart", kind: "tool", file: "SelectedText.qml" },
    { id: "screentext", n: [426, 371], name: "Ask about the screen", about: "Pick a part, and translate the words in it or ask about them", icon: "center_focus_strong", group: "smart", kind: "service", file: "ScreenText.qml", needs: "tesseract",
      does: [{ id: "pick", name: "Ask about a part of the screen", about: "Translate it or ask something", icon: "center_focus_strong" }],
      opts: [{ key: "to", name: "Translate into", type: "choice", start: "English", options: LANGS }] },
    { id: "scenewords", n: [433], name: "A scene from a sentence", about: "Say what it should feel like, look at it, and keep it or put it back", icon: "auto_awesome_mosaic", group: "smart", kind: "tool", file: "SceneWords.qml" }
];
