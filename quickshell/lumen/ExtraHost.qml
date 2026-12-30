import QtQuick
import Quickshell
import "extras" as All      // so Quickshell knows the folder, and one file in it can use another

// Loads the extras that are on. One that's broken only takes itself down.
Scope {
    Variants {
        model: Extras.services.map(e => e.file)
        LazyLoader { required property string modelData; source: Qt.resolvedUrl("extras/" + modelData); active: true }
    }
    // a tool's file has a window in it, and calls Extras.shut(its id) when that closes
    Variants {
        model: [...new Set(Extras.windows.map(id => Extras.get(id)).filter(e => e.kind === "tool").map(e => e.file))]      // a few tools can share one window
        LazyLoader { required property string modelData; source: Qt.resolvedUrl("extras/" + modelData); active: true }
    }
}
