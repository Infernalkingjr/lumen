import QtQuick
import "ActionRules.js" as Rules

// Waits for a key to be pressed: start(), then picked(key) or refused(why)
Item {
    id: grab
    property bool on: false
    signal picked(string key)
    signal refused(string why)
    function start() { on = true; Binds.sync(); Binds.listen(true); wait.restart(); forceActiveFocus() }
    function stop() { if (!on) return; on = false; wait.stop(); Binds.listen(false) }
    onActiveFocusChanged: if (!activeFocus) stop()
    onVisibleChanged: if (!visible) stop()
    Component.onDestruction: stop()
    Timer { id: wait; interval: 11500; onTriggered: grab.stop() }
    Keys.onShortcutOverride: e => e.accepted = grab.on
    Keys.onPressed: e => {
        if (!grab.on) return;
        e.accepted = true;
        if (e.isAutoRepeat) return;
        const mods = { meta: !!(e.modifiers & Qt.MetaModifier), ctrl: !!(e.modifiers & Qt.ControlModifier), alt: !!(e.modifiers & Qt.AltModifier), shift: !!(e.modifiers & Qt.ShiftModifier) };
        if (e.key === Qt.Key_Escape && !mods.meta && !mods.ctrl && !mods.alt) { stop(); return }
        if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_CapsLock, Qt.Key_NumLock].includes(e.key)) return;
        const typing = e.text !== "" || [Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Backspace, Qt.Key_Delete, Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(e.key) || e.nativeScanCode < 66;
        const k = Rules.key(e.nativeScanCode, mods, typing ? "type" : "free");
        stop();
        if (k) picked(k); else refused("That one is for typing. Try it with Super, Ctrl or Alt");
    }
}
