import QtQuick
import ".."

ForumFlag {
    id: p
    extra: "pokes"; key: "poke"
    function look() {
        if (!Forum.pokes.length) return;
        for (const k of Forum.pokes) {
            const f = Forum.friends.find(f => f.name === k.by), back = f?.poke === true;
            Forum.tell({ key: "poke" + k.by, title: k.by + " poked you", icon: "touch_app", image: Forum.faces[k.by] ?? "", button: back ? "Poke back" : "", run: back ? () => Forum.act({ do: "poke", id: f.id }) : null });
        }
        Forum.send({ do: "poked" }, () => {});
    }
    readonly property var now: Forum.pokes
    onNowChanged: look()
}
