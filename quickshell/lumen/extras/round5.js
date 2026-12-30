.pragma library
// See ExtraRules.js for what goes in here
const S = (key, name, start, about) => ({ key: key, name: name, type: "switch", start: start, about: about });
const C = (key, name, start, list) => ({ key: key, name: name, type: "choice", start: start, options: list.map(o => ({ v: o[0], name: o[1] })) });
const T = (key, name, start, about, max) => ({ key: key, name: name, type: "text", start: start, max: max ?? 400, enter: true, about: about });
const K = { key: "key", name: "Shortcut", type: "key", start: "" };
const LIST = [
    { id: "panelsize", n: [22], name: "A size for each panel", about: "Pull the corner of an open panel. Each one remembers it. Twice on the corner puts it back", icon: "open_in_full", group: "island", kind: "core" },
    { id: "lockedit", n: [87], name: "Arrange the lock screen", about: "Lumen's own lock: where things are, how big, and what's there. The password box always stays", icon: "dashboard_customize", group: "lock", kind: "tool", file: "LockEdit.qml" },
    { id: "phoneaway", n: [83], name: "Lock when your phone leaves", about: "A phone you pick, while it's connected over Bluetooth. It only locks, it never opens anything", icon: "phonelink_lock", group: "lock", kind: "service", window: true, file: "PhoneAway.qml",
      opts: [C("after", "After", 20, [[5, "5 s"], [20, "20 s"], [60, "A minute"], [180, "3 min"]])] },
    // ---------- sound ----------
    { id: "duck", n: [112], name: "Quiet music under a video", about: "Your music fades down while another app makes sound, and comes back after it", icon: "hearing", group: "music", kind: "service", file: "Duck.qml",
      opts: [C("to", "Down to", 25, [[10, "10%"], [25, "25%"], [50, "50%"]]), T("app", "Music app", "", "Empty: the one that's playing", 60)] },
    { id: "evenloud", n: [123], name: "Every app as loud", about: "Turns the loud apps down. It takes a few seconds, and leaves alone what you set yourself", icon: "graphic_eq", group: "music", kind: "service", file: "EvenLoud.qml",
      opts: [C("level", "How loud", 0.3, [[0.18, "Soft"], [0.3, "Normal"], [0.5, "Loud"]])] },
    // ---------- keys and mouse ----------
    { id: "drawemoji", n: [387], name: "Draw an emoji", about: "Draw it roughly and pick the one you meant. It's copied", icon: "gesture", group: "input", kind: "tool", file: "DrawEmoji.qml", needs: "wl-copy" },
    { id: "tablet", n: [392], name: "Drawing tablet", about: "Which screen it covers, how much of it, and which way it's turned", icon: "stylus_note", group: "input", kind: "service", file: "Tablet.qml",
      opts: [C("part", "It covers", "one", [["all", "All screens"], ["one", "The screen you're on"], ["most", "Its middle, three quarters"], ["half", "Its middle, half"]]), C("turn", "Turned", 0, [[0, "No"], [1, "90°"], [2, "180°"], [3, "270°"]]),
             S("left", "Left-handed", false), S("mouse", "Moves like a mouse", false, "From where the pointer is, not to where the pen is")] },
    { id: "padmouse", n: [391], name: "Controller moves the mouse", about: "Left stick moves, right one scrolls, A and B click. Not while a window fills the screen", icon: "sports_esports", group: "input", kind: "service", file: "PadMouse.qml", needs: "python3",
      opts: [C("speed", "Speed", 1, [[0.6, "Slow"], [1, "Normal"], [1.6, "Fast"]])] },
    { id: "dictate", n: [389], name: "Write by talking", about: "Once to start, once more to stop: what you said is typed. It's understood on this computer", icon: "mic", group: "input", kind: "service", file: "Dictate.qml",
      does: [{ id: "go", name: "Write by talking", about: "Starts listening, or stops and types it", icon: "mic" }], opts: [T("model", "Whisper model", "", "~/models/ggml-base.bin"), T("lang", "Language", "auto", "en, ko or auto", 8), K] },
    { id: "askvoice", n: [427], name: "Ask with your voice", about: "What you say goes to Ask, as if you typed it", icon: "record_voice_over", group: "smart", kind: "service", file: "Dictate.qml",
      does: [{ id: "go", name: "Ask with your voice", about: "Starts listening, or stops and asks", icon: "record_voice_over" }], opts: [T("model", "Whisper model", "", "~/models/ggml-base.bin"), T("lang", "Language", "auto", "en, ko or auto", 8), K] },
    // ---------- files and pictures ----------
    { id: "signpdf", n: [43], name: "Sign a PDF", about: "Draw your name once, put it on the page. A copy is saved. It's a picture, not a certificate", icon: "signature", group: "files", kind: "tool", file: "SignPdf.qml", needs: "qpdf" },
    { id: "hidewords", n: [352], name: "Cover names in a picture", about: "Finds names you list, addresses and numbers. Click any word, or pull a box over a face", icon: "visibility_off", group: "shots", kind: "tool", file: "HideWords.qml", needs: "tesseract",
      opts: [T("names", "Names to cover", "", "Alex, Sam Kite", 600)] },
    { id: "gifface", n: [99], name: "Video as a profile picture", about: "A few seconds of a video as a small square GIF, for wherever that's allowed", icon: "gif_box", group: "shots", kind: "tool", file: "GifFace.qml", needs: "ffmpeg" },
    { id: "mapwall", n: [306], name: "Wallpaper from a game map", about: "One of your Minecraft worlds from above. It only reads the world", icon: "map", group: "wall", kind: "tool", file: "MapWall.qml", needs: "python3" },
    { id: "camlook", n: [368], name: "Camera looks for calls", about: "Starts a second camera with a look. Pick that one in the call. Needs a v4l2loopback camera", icon: "photo_camera_front", group: "shots", kind: "service", file: "CamLook.qml", needs: "ffmpeg",
      does: [{ id: "go", name: "Camera with a look", about: "Starts it, or turns it off", icon: "photo_camera_front" }],
      opts: [C("look", "Look", "warm", [["mirror", "Mirrored"], ["warm", "Warm"], ["grey", "Black and white"], ["soft", "Soft"], ["near", "Closer"], ["blocks", "Blocks"], ["hidden", "Blurred, all of it"]])] },
    // ---------- the computer ----------
    { id: "cleanup", n: [405], name: "Old packages", about: "What old downloads and leftovers take up. A terminal does the rest, and asks first", icon: "cleaning_services", group: "system", kind: "tool", file: "CleanUp.qml", needs: "pacman" },
    { id: "vms", n: [423], name: "Virtual machines", about: "The ones virt-manager knows. It shows them and starts them", icon: "computer", group: "system", kind: "tool", file: "Machines.qml", needs: "virsh" }
];
