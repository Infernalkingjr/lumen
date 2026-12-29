.pragma library
// See ExtraRules.js for what goes in here
const LIST = [
    { id: "forumcards", n: [244, 245, 234, 268], name: "Reactions, polls and lists in the forum", about: "React, vote, tick off a shared list, countdowns, events with who's coming", icon: "ballot", group: "together", kind: "core" },
    { id: "forumsearch", n: [257], name: "Search the forum", about: "For your chats, threads, scenes and people, in the chat panel", icon: "search", group: "together", kind: "core" },
    { id: "friends", n: [237], name: "Friends", about: "Who's online, what they're doing, a poke, and your own status", icon: "group", group: "together", kind: "tool", file: "Friends.qml" },
    { id: "friendsbar", n: [227], name: "Who's online", about: "Friends from the forum who show that they're online", icon: "group", group: "together", kind: "piece", file: "FriendsBar.qml" },
    { id: "friendnote", n: [193], name: "Say when a friend comes online", about: "Only friends who show it", icon: "person_add", group: "together", kind: "service", file: "FriendNote.qml" },
    { id: "pokes", n: [232], name: "Friends can poke me", about: "A small card, at most once an hour from each", icon: "touch_app", group: "together", kind: "service", file: "Pokes.qml" },
    { id: "scenestatus", n: [238], name: "Status follows the scene", about: "A scene can say what you're doing on the forum", icon: "mood", group: "together", kind: "service", file: "SceneStatus.qml",
      opts: [{ key: "map", name: "Scene: status", type: "text", start: "", max: 400, about: "Night: Asleep, Class: In class" }] },
    { id: "nextup", n: [246, 270], name: "What's coming up", about: "The next countdown or event from your forum chats", icon: "event", group: "together", kind: "piece", file: "NextUp.qml" },
    { id: "forumscenes", n: [251, 252, 258, 259], name: "Scenes from the forum", about: "Try one for 5 minutes, and vote in the desktop battle", icon: "photo_library", group: "together", kind: "tool", file: "ForumScenes.qml" },
    { id: "sceneday", n: [260], name: "Scene of the day", about: "One card a day with a scene from the forum", icon: "wallpaper", group: "together", kind: "service", file: "SceneDay.qml" },
    { id: "forumweek", n: [271], name: "The week on the forum", about: "One card a week with what was talked about and what's coming up", icon: "calendar_view_week", group: "together", kind: "service", file: "ForumWeek.qml",
      opts: [{ key: "day", name: "On", type: "choice", start: 1, options: [{ v: 1, name: "Monday" }, { v: 5, name: "Friday" }, { v: 6, name: "Saturday" }, { v: 0, name: "Sunday" }] }] },
    { id: "plans", n: [265, 266], name: "What Lumen gets next", about: "The list of what's being built, and your votes for what's next", icon: "how_to_vote", group: "together", kind: "tool", file: "Plans.qml" },
    { id: "bugreport", n: [263, 264], name: "Report a problem", about: "A thread in Lumen help, with the versions filled in. You see all of it first", icon: "bug_report", group: "together", kind: "tool", file: "BugReport.qml" },
    { id: "doodle", n: [248], name: "Send a drawing", about: "Draw something small and send it to a friend on the forum", icon: "draw", group: "together", kind: "tool", file: "Doodle.qml" },
    { id: "phonebar", n: [29], name: "Phone battery", about: "From Phone Link, while the phone is connected", icon: "smartphone", group: "together", kind: "piece", file: "PhoneBar.qml", needs: "phone-link" },
    { id: "phonedrop", n: [26], name: "Dropped files to the phone", about: "Drop files on the island, press Send, and they're on the phone", icon: "send_to_mobile", group: "together", kind: "service", file: "PhoneDrop.qml", needs: "phone-link" },
    { id: "phoneclip", n: [28], name: "Copy here, paste on the phone", about: "Puts what you copied on the phone when you press Send", icon: "content_paste_go", group: "together", kind: "tool", file: "PhoneClip.qml", needs: "phone-link" }
];
