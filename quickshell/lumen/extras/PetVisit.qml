import QtQuick
import Quickshell
import ".."
import "pets.js" as Pets

// Your pet goes to a friend's island, and theirs comes to yours. A visit is four minutes
Scope {
    id: root
    readonly property int stay: 240000
    readonly property string who: Extras.opt("islandpet", "who")
    Connections { target: Extras; function onAct(id, what) { if (id === "petvisit" && what === "go") { if (Guest.out) Action.show("pets", "It's still away"); else Extras.open("petvisit") } } }
    Handed { kind: "pet"; onCame: h => { if (!Pets.PETS[h.data]) return; Guest.here = { by: h.by, kind: h.data }; leave.restart() } }
    Timer { id: leave; interval: root.stay; onTriggered: Guest.here = null }
    Timer { id: back; interval: root.stay; onTriggered: Guest.out = false }
    Component.onDestruction: { Guest.here = null; Guest.out = false }
    LazyLoader {
        active: Extras.windows.includes("petvisit")
        FriendPicker {
            id: win
            extra: "petvisit"; title: "Where should it go?"; knows: "hand"; button: "Go"; done: "On its way"; ready: !Guest.out
            onPicked: f => Forum.send({ do: "hand", id: f.id, kind: "pet", data: root.who }, a => { if (!a.error) { Guest.out = true; back.restart() } if (win) win.took(f.id, a) })
            top: Component { Label { wrapMode: Text.Wrap; color: Theme.subtext; text: "They see it if they have this on too. It's back in four minutes" } }
        }
    }
}
