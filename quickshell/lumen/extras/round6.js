.pragma library
// See ExtraRules.js for what goes in here. All of these go through the phone-link command, which has its own switches and its own rules
const LIST = [
    { id: "phonehub", n: [27, 33, 197, 213, 393], name: "What the phone does here", about: "Touchpad, second screen, camera, scans, new photos, its notifications. A switch for each", icon: "phonelink_setup", group: "system", kind: "tool", file: "PhoneHub.qml", needs: "phone-link" },
    { id: "phonetexts", n: [30], name: "Texts from the phone", about: "Read and answer them here. They're asked for when you open it, and nothing is kept", icon: "sms", group: "system", kind: "tool", file: "PhoneTexts.qml", needs: "phone-link" },
    { id: "phonesend", n: [198], name: "Send to the phone", about: "Your own words, or a notification from here, as one on the phone", icon: "send_to_mobile", group: "system", kind: "tool", file: "PhoneSend.qml", needs: "phone-link" },
    { id: "phonesafe", n: [35], name: "Folders the phone opens", about: "Encrypted here, opened with a yes on the phone. A code opens them without it", icon: "folder_managed", group: "system", kind: "tool", file: "PhoneSafe.qml", needs: "phone-link" },
    { id: "phonelive", n: [32], name: "What the phone is doing", about: "Shows when it's the touchpad, a screen or the camera here. A click ends it", icon: "phonelink", group: "bar", kind: "piece", file: "PhoneLive.qml", needs: "phone-link" }
];
