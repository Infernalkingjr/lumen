import QtQuick
import ".."

// A friend's pet on a visit. It waits on the other side of the island
Pet {
    guest: true
    kind: Guest.here?.kind ?? ""
    says: (Guest.here?.by ?? "") + "'s pet"
    function hello() { if (!kind) return; at = half + 60; to = at; turned = true; doing = "wave"; step = 0; rest = 30 }
    onKindChanged: hello()
    Component.onCompleted: hello()
}
