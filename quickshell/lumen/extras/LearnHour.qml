import QtQuick
import Quickshell
import ".."

// The counting is in LaunchMore.qml. Here it only forgets
Scope { Connections { target: Extras; function onAct(id, what) { if (id === "learnhour") { LaunchMore.forgetOpened(); Action.show("delete_sweep", "Forgotten") } } } }
