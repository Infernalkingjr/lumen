.pragma library
// See ExtraRules.js for what goes in here
const LIST = [
    { id: "chatheads", n: [250], name: "Faces for new messages", about: "They float at the side of the screen until you've read them. Drag them where you like", icon: "chat_bubble", group: "together", kind: "service", file: "ChatHeads.qml" },
    { id: "sendfile", n: [45, 46, 228], name: "Send a file to a friend", about: "Drag one to the side of the screen. It goes to the forum, and is gone after a day", icon: "upload_file", group: "together", kind: "service", window: true, file: "SendFile.qml",
      opts: [{ key: "side", name: "Side", type: "choice", start: "right", options: [{ v: "left", name: "Left" }, { v: "right", name: "Right" }] },
             { key: "hours", name: "Gone after", type: "choice", start: 24, options: [{ v: 1, name: "1 hour" }, { v: 24, name: "1 day" }, { v: 72, name: "3 days" }] }] },
    { id: "sharenote", n: [223], name: "Send a sticky note", about: "A button on the notes on your desktop sends one to a friend", icon: "sticky_note_2", group: "together", kind: "service", window: true, file: "ShareNote.qml" },
    { id: "friendclip", n: [233], name: "Clipboard for two", about: "Hand a friend what you copied. Only when you press the key, and they press Copy", icon: "content_paste_go", group: "together", kind: "service", window: true, file: "FriendClip.qml",
      does: [{ id: "send", name: "Hand over what I copied", about: "To a friend on the forum", icon: "content_paste_go" }, { id: "take", name: "Copy what a friend handed me", about: "The last one", icon: "content_paste" }, { id: "report", name: "Report what a friend handed me", about: "To the forum's moderators, within ten minutes", icon: "flag" }],
      opts: [{ key: "key", name: "Key", type: "key", start: "" }, { key: "friend", name: "Always to", type: "text", start: "", max: 20, enter: true, about: "A name. Without one it asks" }] },
    { id: "studyroom", n: [226], name: "Study together", about: "One timer for you and your friends, from a chat on the forum", icon: "timer", group: "together", kind: "widget", file: "StudyRoom.qml",
      opts: [{ key: "minutes", name: "A round is", type: "choice", start: 25, options: [{ v: 15, name: "15 min" }, { v: 25, name: "25 min" }, { v: 45, name: "45 min" }, { v: 60, name: "1 hour" }] }] },
    { id: "photowall", n: [236], name: "Photo wall", about: "The newest pictures from your chats", icon: "photo_library", group: "together", kind: "widget", file: "PhotoWall.qml",
      opts: [{ key: "chat", name: "Only from", type: "text", start: "", max: 60, enter: true, about: "The name of a chat" }] },
    { id: "playing", n: [239, 240], name: "What friends are playing", about: "They see your game too. With an address, one click joins", icon: "sports_esports", group: "together", kind: "service", file: "Playing.qml",
      opts: [{ key: "join", name: "Where friends can join me", type: "text", start: "", max: 70, enter: true, about: "A server's address. Your friends see it" },
             { key: "prism", name: "Prism instance to join with", type: "text", start: "", max: 80, enter: true, about: "Without one, the address is copied" }] },
    { id: "alongside", n: [105, 231], name: "Listen along", about: "The song a friend is hearing, at the same second. They see yours too", icon: "headphones", group: "together", kind: "service", window: true, file: "ListenAlong.qml", needs: "yt-dlp",
      does: [{ id: "with", name: "Listen along with a friend", about: "The same song at the same second", icon: "headphones" }, { id: "stop", name: "Stop listening along", about: "Only for you", icon: "headset_off" }],
      opts: [{ key: "share", name: "Friends see my song", type: "switch", start: true }] },
    { id: "petvisit", n: [453], name: "Pets visit", about: "Send yours to a friend's island for a few minutes, and get visitors", icon: "pets", group: "together", kind: "service", window: true, file: "PetVisit.qml", skin: "PetGuest.qml",
      does: [{ id: "go", name: "Send my pet to a friend", about: "It comes back by itself", icon: "pets" }] },
    { id: "friendgift", n: [247], name: "Surprises from friends", about: "What a friend left for your birthday comes on that day, with confetti", icon: "featured_seasonal_and_gifts", group: "together", kind: "service", file: "Surprise.qml" }
];
