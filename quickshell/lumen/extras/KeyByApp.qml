import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// One key that does something else in each app
Scope {
    HotKey {
        extra: "keybyapp"; name: "Depends on the app"
        onDown: {
            const id = Hyprland.activeToplevel ? Hidden.entry(Hyprland.activeToplevel)?.id ?? "" : "", o = k => Extras.opt("keybyapp", k), n = [1, 2, 3, 4].find(n => o("app" + n) && o("app" + n) === id), what = n ? o("do" + n) : o("other");
            if (what) Action.act(what); else Action.show("keyboard", "Nothing picked for this app");
        }
    }
}
