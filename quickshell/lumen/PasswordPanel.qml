import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "PromptRules.js" as Rules

// An app needs your password. What's typed is only in the box below: it goes from there to polkit, and the box is emptied after every try,
// when it's cancelled, too late, locked or another request comes. Nothing is written down, and no other file can read or fill it.
Item {
    id: root
    implicitWidth: 460; implicitHeight: col.implicitHeight + 36
    readonly property var flow: Prompt.flow
    readonly property string me: Quickshell.env("USER") ?? ""
    readonly property var words: Rules.words(flow?.message, flow?.actionId)
    readonly property var people: { const all = Array.from(flow?.identities ?? []), us = all.filter(i => !i.isGroup); return us.length ? us : all }
    readonly property bool asks: flow?.isResponseRequired ?? false
    readonly property bool shown: flow?.responseVisible ?? false
    property bool checking: false
    property string wrong: ""
    property bool switching: false

    // The box only takes keys once the keyboard is really here, and nobody was in the middle of typing something else
    readonly property bool here: Window.active
    property bool calm: false
    Binding { target: Prompt; property: "here"; value: root.here }
    // until then the box says so: what's typed too early goes to the window behind
    property bool slow: false
    Timer { interval: 1500; running: !root.here; onTriggered: root.slow = true; onRunningChanged: if (running) root.slow = false }
    // with nothing to read above it, it doesn't take a password
    readonly property bool ready: here && calm && asks && !checking && line.text !== "" && warning.text !== ""
    function hush() { calm = false; settle.restart() }
    Timer { id: settle; interval: 450; running: true; onTriggered: root.calm = true }
    onHereChanged: { box.text = ""; hush() }

    function wipe() { box.text = "" }
    onFlowChanged: { wipe(); wrong = ""; checking = false; hush(); box.forceActiveFocus() }
    Component.onCompleted: box.forceActiveFocus()
    Component.onDestruction: wipe()
    Connections {
        target: root.flow
        function onIsResponseRequiredChanged() { root.wipe(); if (root.asks) root.checking = false }
        function onInputPromptChanged() { root.wipe() }
        function onSupplementaryMessageChanged() { if (!root.flow.supplementaryIsError) root.checking = false }        // now it wants something else
        function onAuthenticationFailed() { root.wipe(); root.checking = false; if (root.switching) return; root.wrong = root.flow?.supplementaryIsError && Rules.note(root.flow.supplementaryMessage) || "That wasn't right. Try again"; shake.restart(); capsSoon.restart() }
    }
    function send() {
        if (!ready || !flow || box.text === "" && Rules.secret(flow.inputPrompt)) return;
        const said = box.text; wipe(); wrong = ""; checking = true; flow.submit(said);
    }
    // a right password can be typed wrong
    property bool caps: false
    Timer { id: capsSoon; interval: 60; running: true; onTriggered: keys.running = true }
    Process { id: keys; command: ["hyprctl", "devices", "-j"]; stdout: StdioCollector { onStreamFinished: { try { root.caps = JSON.parse(text).keyboards.some(k => k.capsLock) } catch (e) { root.caps = false } } } }
    function pick(who) { if (!flow || checking || Rules.same(flow.selectedIdentity, who)) return; wipe(); wrong = ""; switching = true; flow.selectedIdentity = who; switching = false; hush(); box.forceActiveFocus(); Prompt.typed() }
    function no() { wipe(); Prompt.dropped() }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12
        RowLayout {
            spacing: 14; Layout.fillWidth: true
            Rectangle { Layout.alignment: Qt.AlignTop; implicitWidth: 42; implicitHeight: 42; radius: Theme.r(14); color: Theme.alpha(Theme.accent, 0.18); Icon { anchors.centerIn: parent; name: "lock"; size: 22; filled: true; color: Theme.accent } }
            Label { text: root.words.title; Layout.fillWidth: true; font.pixelSize: Theme.px(15); font.weight: Font.DemiBold }
        }
        // polkit's own words, all of them: a long one scrolls
        Rectangle {
            Layout.fillWidth: true; implicitHeight: Math.min(line.implicitHeight, 132) + 18; radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.06)
            Flickable {
                id: page
                anchors { fill: parent; margins: 9; leftMargin: 12; rightMargin: 12 }
                contentHeight: line.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                Label { id: line; width: parent.width - 8; text: root.words.text; onTextChanged: page.contentY = 0; wrapMode: root.words.command ? Text.WrapAnywhere : Text.Wrap; elide: Text.ElideNone; font.family: root.words.command ? Theme.mono : Theme.font; font.pixelSize: Theme.px(root.words.command ? 12 : 13) }
            }
            Rectangle { visible: page.contentHeight > page.height; anchors { right: parent.right; rightMargin: 5 } y: 9 + page.visibleArea.yPosition * page.height; width: 3; height: page.visibleArea.heightRatio * page.height; radius: 2; color: Theme.subtext }
        }
        Label { visible: page.contentHeight > page.height + 1; text: page.atYEnd ? "That was all of it" : "There's more of it. Scroll down"; color: page.atYEnd ? Theme.subtext : Theme.red; font.pixelSize: Theme.px(12); Layout.topMargin: -4 }
        Label { visible: text !== ""; text: root.words.hidden; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.red; font.pixelSize: Theme.px(12) }
        Label { id: warning; text: root.words.warn; Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.words.strong ? Theme.text : Theme.subtext; font.pixelSize: Theme.px(12) }
        Flow {
            visible: root.people.length > 1; Layout.fillWidth: true; spacing: 6
            Repeater { model: root.people; PillButton { required property var modelData; implicitHeight: 30; icon: modelData.isGroup ? "group" : "person"; text: Rules.plain(modelData.displayName || modelData.string, 40); primary: Rules.same(root.flow?.selectedIdentity, modelData); onClicked: root.pick(modelData) } }
        }
        Item {
        Layout.fillWidth: true; implicitHeight: 46
        // a finger or a key: only what it says, until it asks for something. The box stays, for Escape
        RowLayout {
            id: other
            readonly property string says: root.asks || root.checking || root.flow?.supplementaryIsError ? "" : Rules.note(root.flow?.supplementaryMessage)
            anchors.fill: parent; visible: says !== ""; spacing: 10
            Icon { name: Rules.finger(other.says) ? "fingerprint" : "info"; size: 28; color: Theme.accent }
            Label { text: other.says; Layout.fillWidth: true; wrapMode: Text.Wrap; maximumLineCount: 2; font.pixelSize: Theme.px(14) }
        }
        Rectangle {
            id: frame
            opacity: other.visible ? 0 : root.here || root.checking ? 1 : 0.5
            anchors.fill: parent; radius: Theme.r(23); color: Theme.alpha(Theme.text, 0.07); clip: true
            border.width: root.wrong && !box.text ? 1 : 0; border.color: Theme.red
            transform: Translate { id: push }
            SequentialAnimation { id: shake; NumberAnimation { target: push; property: "x"; to: -7; duration: Theme.ms(45) } NumberAnimation { target: push; property: "x"; to: 7; duration: Theme.ms(70) } NumberAnimation { target: push; property: "x"; to: 0; duration: Theme.ms(70) } }
            RowLayout {
                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                spacing: 10
                Icon { name: root.checking ? "progress_activity" : root.shown ? "chat" : "key"; size: 19; color: root.wrong && !box.text ? Theme.red : Theme.accent }
                TextInput {
                    id: box
                    Layout.fillWidth: true
                    enabled: true; focus: true; readOnly: !root.ready; clip: true; maximumLength: 500; selectByMouse: false
                    echoMode: root.shown ? TextInput.Normal : TextInput.Password; passwordCharacter: "•"
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(16); cursorVisible: root.ready && activeFocus
                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) { e.accepted = true; if (root.calm) root.no(); return }
                        if (e.key === Qt.Key_CapsLock) capsSoon.restart();
                        if (e.key === Qt.Key_Tab) { e.accepted = true; if (root.calm && root.people.length > 1) root.pick(root.people[(root.people.findIndex(p => Rules.same(p, root.flow.selectedIdentity)) + 1) % root.people.length]); return }
                        if (!root.ready) { e.accepted = true; if (!root.calm) settle.restart(); return }
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; if (!e.isAutoRepeat && box.text !== "") root.send(); return }
                        // nothing in here can be taken out again
                        if (e.matches(StandardKey.Copy) || e.matches(StandardKey.Cut)) e.accepted = true;
                        Prompt.typed();
                    }
                    Label {
                        anchors.fill: parent; visible: !box.text; color: root.wrong && !root.checking ? Theme.red : Theme.muted; font.pixelSize: Theme.px(14)
                        text: root.checking ? "Checking" : !root.here ? (root.slow ? "Click here to type" : "One moment") : root.wrong ? root.wrong : Rules.ask(root.flow?.inputPrompt, root.flow?.selectedIdentity?.string, root.me)
                    }
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: box.forceActiveFocus() }
        }
        }
        RowLayout {
            spacing: 8; Layout.fillWidth: true
            ColumnLayout {
                spacing: 1; Layout.fillWidth: true
                Label { visible: root.caps; text: "Caps Lock is on"; color: Theme.red; font.pixelSize: Theme.px(11) }
                Label { visible: Prompt.more > 0; text: Prompt.more === 1 ? "One more waits after this" : Prompt.more + " more wait after this"; color: Theme.subtext; font.pixelSize: Theme.px(11) }
                Label { text: Rules.plain(root.flow?.actionId, 300) || "It doesn't say which action this is"; Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone; color: Theme.subtext; font.family: Theme.mono; font.pixelSize: Theme.px(10) }
            }
            PillButton { text: "Cancel"; onClicked: root.no() }
            PillButton { visible: !other.visible; text: "Allow"; primary: true; enabled: root.ready && (box.text !== "" || !Rules.secret(root.flow?.inputPrompt ?? "")); onClicked: root.send() }
        }
    }
}
