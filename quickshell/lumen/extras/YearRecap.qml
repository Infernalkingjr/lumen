import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "Round3Rules.js" as Rules

// Your year in music as one picture, from what Lumen wrote down. Saving it is all it does: nothing is posted
ExtraWindow {
    id: win
    extra: "yearrecap"; title: "Your year in music"; implicitWidth: 560; implicitHeight: 790
    property int year: { const d = new Date(); return d.getMonth() === 0 && d.getDate() < 20 ? d.getFullYear() - 1 : d.getFullYear() }
    readonly property var y: Rules.year(Songs.list, year)
    readonly property int peak: Math.max(1, ...y.months)
    readonly property string file: (Quickshell.env("XDG_PICTURES_DIR") || Lumen.home + "/Pictures") + "/music-" + year + ".png"
    property string say: ""
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        ToolHead {
            title: "Your year in music"; about: win.say || (win.y.plays ? "Only what played while Lumen kept the song history" : Extras.on("songhistory") ? "Nothing yet. A song counts after half a minute" : "Switch on \"Remember what was playing\" first")
            IconButton { icon: "chevron_left"; onClicked: { win.say = ""; win.year-- } }
            IconButton { icon: "chevron_right"; enabled: win.year < new Date().getFullYear(); opacity: enabled ? 1 : 0.3; onClicked: { win.say = ""; win.year++ } }
            PillButton { visible: win.y.plays > 0; icon: "download"; text: "Save"; primary: true; onClicked: card.grabToImage(r => { win.say = r.saveToFile(win.file) ? "Saved as " + win.file.replace(Lumen.home, "~") : "Couldn't save it" }, Qt.size(1080, Math.round(1080 * card.height / card.width))) }
        }
        Rectangle {
            id: card
            visible: win.y.plays > 0; Layout.fillWidth: true; Layout.fillHeight: true; color: Theme.bg; radius: 0
            Column {
                anchors { fill: parent; margins: 30 } spacing: 18
                Row { spacing: 14; Label { text: win.year; font.family: Theme.big; font.pixelSize: 64; font.weight: Font.Black; color: Theme.accent } Column { anchors.verticalCenter: parent.verticalCenter; Label { text: win.y.plays + (win.y.plays === 1 ? " song played" : " songs played"); font.pixelSize: 17; font.weight: Font.DemiBold } Label { text: win.y.songs.length + " different, by " + win.y.artists.length + (win.y.artists.length === 1 ? " artist" : " artists"); color: Theme.subtext; font.pixelSize: 14 } } }
                Column {
                    width: parent.width; spacing: 7
                    Label { text: "Most played"; color: Theme.subtext; font.pixelSize: 13 }
                    Repeater {
                        model: win.y.songs.slice(0, 5)
                        Item {
                            id: s
                            required property var modelData
                            required property int index
                            width: parent.width; height: 40
                            Label { width: 34; anchors.verticalCenter: parent.verticalCenter; text: s.index + 1; font.family: Theme.big; font.pixelSize: 25; font.weight: Font.Bold; color: s.index ? Theme.muted : Theme.accent }
                            Column { x: 38; width: parent.width - 90; anchors.verticalCenter: parent.verticalCenter; Label { width: parent.width; text: s.modelData.t; font.pixelSize: 16; font.weight: Font.DemiBold } Label { width: parent.width; text: s.modelData.a; color: Theme.subtext; font.pixelSize: 12 } }
                            Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: s.modelData.n + "×"; color: Theme.subtext; font.pixelSize: 14 }
                        }
                    }
                }
                Column { width: parent.width; spacing: 5; Label { text: "Mostly"; color: Theme.subtext; font.pixelSize: 13 } Label { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; text: Rules.and(win.y.artists.slice(0, 3).map(a => a.a)); font.pixelSize: 19; font.weight: Font.DemiBold } }
                Item {
                    width: parent.width; height: 104
                    Repeater {
                        model: 12
                        Item {
                            id: m
                            required property int index
                            x: index * parent.width / 12; width: parent.width / 12; height: parent.height
                            Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 } width: parent.width * 0.62; height: Math.max(3, 80 * win.y.months[m.index] / win.peak); radius: Theme.r(6); color: win.y.months[m.index] === win.peak ? Theme.accent : Theme.alpha(Theme.text, 0.2) }
                            Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: "JFMAMJJASOND"[m.index]; color: Theme.subtext; font.pixelSize: 11 }
                        }
                    }
                }
                Label { visible: win.y.hour >= 0; text: "Most of it around " + Theme.time(new Date(2020, 0, 1, win.y.hour)); color: Theme.subtext; font.pixelSize: 13 }
            }
        }
        Item { visible: win.y.plays === 0; Layout.fillHeight: true }
    }
}
