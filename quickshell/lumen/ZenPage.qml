import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "BindRules.js" as Keys
import "ZenRules.js" as Rules

// Zen in the settings: each part of it can be left out
ColumnLayout {
    id: page
    spacing: 8
    component Part: SetRow { id: part; property string key; where: "zen study calm focus"; Switch { on: Zen.prefs[part.key]; onToggled: Zen.flip(part.key) } }
    component Words: Rectangle {
        id: w
        property string key
        property string hint
        Layout.fillWidth: true; implicitHeight: 34; radius: Theme.r(13); color: Theme.alpha(Theme.text, 0.07)
        TextInput {
            id: field
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 600
            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
            Component.onCompleted: text = Zen.prefs[w.key]
            onTextEdited: Zen.set(w.key, text)
            Label { visible: !field.text; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: w.hint; color: Theme.muted; font.pixelSize: Theme.px(12) }
            Connections { target: Zen; function onPrefsChanged() { if (field.text !== Zen.prefs[w.key]) field.text = Zen.prefs[w.key] } }
        }
    }
    SetRow {
        icon: "spa"; title: Zen.name; where: "zen study calm focus"
        about: Zen.on ? "On. Everything goes back when you leave" : "For studying. Everything goes back when you leave"
        PillButton { text: Zen.on ? "Leave" : "Start"; primary: !Zen.on; onClicked: { if (!Zen.on) Lumen.settingsOpen = false; Zen.toggle() } }
    }
    SetRow {
        icon: "keyboard_command_key"; title: "Shortcut"; where: "zen study key"; about: note || Zen.keyTrouble
        property string note: ""
        id: keyRow
        KeyCaps { visible: Zen.prefs.key !== "" && !grab.on; key: Zen.prefs.key }
        Label { visible: grab.on || Zen.prefs.key === ""; text: grab.on ? "Press it now" : "No key"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
        KeyGrab { id: grab; onPicked: k => { const t = Binds.taken(k); if (t) keyRow.note = Keys.name(k) + " already does: " + Binds.what(t); else Zen.set("key", k) } onRefused: why => keyRow.note = why }
        PillButton { implicitHeight: 28; text: grab.on ? "Cancel" : "Change"; onClicked: if (grab.on) grab.stop(); else { keyRow.note = ""; grab.start() } }
        PillButton { implicitHeight: 28; visible: Zen.prefs.key !== "" && !grab.on; icon: "close"; onClicked: { keyRow.note = ""; Zen.set("key", "") } }
    }
    Part { key: "bar"; icon: "toggle_on"; title: "Bar in the island"; about: "The green one, under game mode and low power" }

    Part { key: "music"; icon: "music_note"; title: "Calm music"; about: !Zen.humHere ? "hum isn't on this computer, so your own music goes on" : "hum plays its calm playlist, then goes back to your song" }
    Part { key: "mute"; icon: "volume_off"; title: "Start with other apps silent"; about: "You can still change it in the island" }
    Part {
        key: "wall"; icon: "wallpaper"; title: "Calm wallpaper"; about: "Yours comes back afterwards"
        below: Flow { visible: Zen.prefs.wall; Layout.fillWidth: true; spacing: 6; Repeater { model: Rules.CALM; PillButton { required property var modelData; implicitHeight: 28; text: modelData.name; primary: Zen.prefs.picture === modelData.v; onClicked: Zen.set("picture", modelData.v) } } }
    }
    Part { key: "widgets"; icon: "widgets"; title: "Hide widgets"; about: "All but Now playing" }
    Part { key: "game"; icon: "sports_esports"; title: "Turn game mode off"; about: "It comes back on if it was" }
    Part { key: "notes"; icon: "notifications_paused"; title: "Notifications wait"; about: "They come up when you leave" }

    Part { key: "social"; icon: "forum"; title: "Block social media"; about: "Apps, and sites in a browser. News stays" }
    Part { key: "games"; icon: "stadia_controller"; title: "Block games" }
    Part { key: "video"; icon: "smart_display"; title: "Block video sites"; about: "YouTube, Netflix, Twitch and others" }
    SetRow {
        icon: "block"; title: "Also block"; about: "Covered, never closed. A comma between them"; where: "zen study apps sites"
        below: ColumnLayout { Layout.fillWidth: true; spacing: 6; Words { key: "apps"; hint: "Apps" } Words { key: "sites"; hint: "Words in a site's title" } }
    }
    SetRow {
        id: ok
        icon: "check_circle"; title: "Always allowed"; about: "Not covered, and not silent"; where: "zen study apps sites mute"
        // what's open or making sound now, to click on
        readonly property var names: [...new Set([...Hyprland.toplevels.values.map(t => Hidden.entry(t)?.name ?? Hidden.app(t)), ...Zen.sounds.map(n => Rules.who(n.properties))])].filter(n => n && !Rules.own(n) && !/quickshell/i.test(n) && !Rules.named([n], Zen.prefs.appsOk)).slice(0, 8)
        below: ColumnLayout {
            Layout.fillWidth: true; spacing: 6
            Words { key: "appsOk"; hint: "Apps" }
            Flow { visible: ok.names.length > 0; Layout.fillWidth: true; spacing: 6; Repeater { model: ok.names; PillButton { required property string modelData; implicitHeight: 28; icon: "add"; text: modelData; onClicked: Zen.set("appsOk", Rules.add(Zen.prefs.appsOk, modelData)) } } }
            Words { key: "sitesOk"; hint: "Words in a site's title" }
        }
    }

    Part { key: "forum"; icon: "chat"; title: "Turn forum chats off"; about: "Lumen Forum. New messages wait there" }
    SetRow {
        icon: "mood"; title: "Status on the forum"; about: Forum.on ? "The one you had comes back" : "Once you're connected to Lumen Forum"; where: "zen study"
        SetChips { options: [...Rules.STATUSES.map(s => ({ v: s, name: s })), { v: "", name: "Off" }]; value: Zen.prefs.status; onPicked: v => Zen.set("status", v) }
    }
    Item { visible: Lumen.settingsFind !== ""; implicitHeight: 1 }
}
