pragma Singleton
import QtQuick
import Quickshell

// How things move when Motion is Smooth (Settings, Animations). Classic is the way it was: nothing in here does anything then.
// The same few lengths and one curve everywhere, so it all moves like one thing. Nothing waits for an animation: a click or a key works at once
Singleton {
    readonly property bool on: Prefs.motion === "smooth" && Theme.ms(1) > 0
    readonly property int quick: 160      // going away
    readonly property int pop: 280        // coming in
    readonly property int move: 300       // making room
    readonly property int grow: 420       // the island itself
}
