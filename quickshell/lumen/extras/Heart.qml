import QtQuick
import Quickshell
import ".."

// One key to like hum's song, or to take it back
Scope {
    id: root
    property bool mine: false        // the heart on the music card says it by itself
    function go() { if (!Play.hum) { Notifs.note({ key: "heart", icon: "heart_broken", title: "hum isn't playing anything", seconds: 3 }); return } mine = true; UpNext.heart() }
    HotKey { extra: "heart"; name: "Like the song"; onDown: root.go() }
    Connections { target: Extras; function onAct(id, what) { if (id === "heart") root.go() } }
    Connections {
        target: UpNext
        function onHearted(how) {
            if (!root.mine) return; root.mine = false;
            Notifs.note(how === null ? { key: "heart", icon: "heart_broken", title: "This hum is too old for that", seconds: 4 } : how.done ? { key: "heart", icon: how.liked ? "favorite" : "heart_minus", title: how.liked ? "Liked" : "Not liked any more", text: how.title + ", " + how.artist, seconds: 3 }
                : { key: "heart", icon: "heart_broken", title: how.calm ? "The calm playlist isn't in your library" : "hum isn't playing anything", seconds: 3 });
        }
    }
}
