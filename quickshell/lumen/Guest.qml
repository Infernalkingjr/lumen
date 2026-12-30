pragma Singleton
import QtQuick
import Quickshell

// Pets on a visit: a friend's one here, and your own one away. extras/PetVisit.qml sets it, the pets on the island look at it
Singleton {
    property var here: null          // { by, kind }
    property bool out: false
}
