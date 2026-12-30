import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "AppSchema.js" as Schema
import "extras/IslandRules.js" as Rules

Rectangle {
    id: card
    property var n
    property bool popup: false
    // extras: the login code in it, and an answer typed right here
    readonly property string code: Extras.on("codes") && n ? Rules.code(n.summary, n.body) : ""
    readonly property bool answers: Extras.on("reply") && (n?.hasInlineReply ?? false)
    readonly property bool typing: answers && Notifs.typing === n
    implicitHeight: col.implicitHeight + 24
    radius: Theme.r(Theme.radiusSmall + 4)
    color: popup ? Theme.alpha(Theme.bg, 0.9) : Theme.alpha(Theme.text, 0.06)
    border.width: popup ? 1 : 0
    border.color: n?.urgency === NotificationUrgency.Critical ? Theme.red : Theme.alpha(Theme.text, 0.08)

    // extras: two fingers to the side put it away, and a click anywhere on it does what the app wants a click to do
    property real slid: 0
    transform: Translate { x: card.slid }
    opacity: 1 - Math.min(0.8, Math.abs(slid) / 260)
    Behavior on slid { enabled: slideBack.running; NumberAnimation { duration: Theme.ms(160) } }
    Timer { id: slideBack; interval: 260; onTriggered: card.slid = 0 }
    WheelHandler {
        enabled: Extras.on("swipeaway") && !!card.n && !card.n.sticky; orientation: Qt.Horizontal; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => { const x = card.slid + (e.pixelDelta.x || e.angleDelta.x / 2); slideBack.stop(); card.slid = x; if (Math.abs(x) > 130) { const n = card.n; card.slid = 0; if (n.always) Notifs.dismissPopup(n); else n.dismiss() } else slideBack.restart() }
    }
    readonly property var opens: Extras.on("cardopens") && n && !n.plain ? (n.actions ?? []).find(a => a.identifier === "default") ?? null : null
    MouseArea { anchors.fill: parent; enabled: card.opens !== null; visible: enabled; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.follow(card.n, card.opens) }
    Dress { kind: "note"; fill: card.color }
    RowLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 12
        Item {
            id: pic
            Layout.alignment: Qt.AlignTop
            implicitWidth: 36; implicitHeight: 36
            readonly property string src: (/^(\/|file:|image:)/.test(card.n?.image ?? "") ? card.n.image : "") || (card.n?.appIcon ? (Quickshell.iconPath(card.n.appIcon, true) || "") : "")
            Rectangle { anchors.fill: parent; radius: Theme.r(10); color: Theme.alpha(Theme.accent, 0.18); visible: pic.src === "" }
            HoverHandler { id: onPic; enabled: Extras.on("bigpics") && /^(\/|file:|image:)/.test(card.n?.image ?? "") }
            Icon { anchors.centerIn: parent; name: card.n?.symbol || "notifications"; color: card.n?.sticky ? Theme.red : Theme.accent; size: 20; visible: pic.src === "" }
            ClippingRectangle {
                anchors.fill: parent; radius: Theme.r(10); color: "transparent"; visible: pic.src !== ""
                Image { anchors.fill: parent; source: pic.src; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(72, 72) }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Label { text: card.n?.appName ?? ""; font.pixelSize: Theme.px(11); color: Theme.subtext; Layout.fillWidth: true }
                component Tap: Icon {
                    id: tap
                    signal tapped()
                    size: 15; color: tapMouse.containsMouse ? Theme.text : Theme.subtext
                    MouseArea { id: tapMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tap.tapped() }
                }
                Label { readonly property var l: Extras.on("snooze") && !card.popup && card.n ? Hush.later.find(l => l.id === String(card.n.id) && l.summary === card.n.summary) : null; visible: !!l; text: l ? "Back at " + Theme.time(new Date(l.at)) : ""; font.pixelSize: Theme.px(11); color: Theme.accent }
                Tap { visible: Extras.on("snooze") && !!card.n && !card.n.always && !Hush.waiting(card.n); name: "snooze"; onTapped: Hush.snooze(card.n) }
                Tap {
                    readonly property bool off: Extras.on("mutetoday") && Hush.muted(card.n?.appName)
                    visible: Extras.on("mutetoday") && !!card.n?.appName && !card.n.always
                    name: off ? "notifications_off" : "notifications_active"; color: off ? Theme.yellow : Theme.subtext
                    onTapped: { const n = card.n; Hush.mute(n.appName, !off); if (card.popup) Notifs.dismissPopup(n) }
                }
                Icon {
                    name: "close"; size: 16; color: Theme.subtext
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                        onClicked: card.popup ? Notifs.dismissPopup(card.n) : card.n.dismiss()
                    }
                }
            }
            Label { text: card.n?.summary ?? ""; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold; Layout.fillWidth: true }
            Label {
                text: card.n?.plain ? card.n.body : Schema.markup(card.n?.body ?? ""); visible: text !== ""
                textFormat: card.n?.plain ? Text.PlainText : Text.StyledText // connected apps send plain text only
                wrapMode: Text.Wrap; maximumLineCount: 4
                font.pixelSize: Theme.px(12); color: Theme.subtext; Layout.fillWidth: true
            }
            Rectangle {     // how far it is (an extra)
                readonly property real at: Notifs.progress(card.n)
                visible: at >= 0
                Layout.fillWidth: true; Layout.topMargin: 5; implicitHeight: 5; radius: 2.5; color: Theme.alpha(Theme.text, 0.12)
                Rectangle { width: parent.width * Math.max(0, parent.at); height: parent.height; radius: 2.5; color: Theme.accent; Behavior on width { NumberAnimation { duration: Theme.ms(200) } } }
            }
            // the picture, big, while the mouse is on it. It stays open while the mouse is on either (an extra)
            Loader {
                id: big
                Layout.fillWidth: true; Layout.topMargin: active ? 6 : 0; visible: active
                active: onPic.enabled && (onPic.hovered || onBig.hovered)
                HoverHandler { id: onBig }
                sourceComponent: ClippingRectangle {
                    implicitHeight: Math.min(260, whole.sourceSize.width > 0 ? width * whole.sourceSize.height / whole.sourceSize.width : 60)
                    radius: Theme.r(12); color: Theme.alpha(Theme.text, 0.05)
                    Image { id: whole; anchors.fill: parent; source: pic.src; fillMode: Image.PreserveAspectFit; asynchronous: true }
                }
            }
            Flow {
                Layout.fillWidth: true; Layout.topMargin: 4
                spacing: 6
                visible: (card.n?.actions?.length ?? 0) > 0 || card.code !== "" || card.answers && !card.typing
                component Pill: Rectangle {
                    id: pill
                    property string text
                    property string icon
                    signal clicked()
                    implicitWidth: pillRow.implicitWidth + 22; implicitHeight: 28; radius: Theme.r(14)
                    color: pillMouse.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.18)
                    Row {
                        id: pillRow
                        anchors.centerIn: parent; spacing: 5
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: pill.icon; size: 15; color: pillMouse.containsMouse ? Theme.accentFg : Theme.accent }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: pill.text; font.pixelSize: Theme.px(12); color: pillMouse.containsMouse ? Theme.accentFg : Theme.text }
                    }
                    MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
                }
                Pill {
                    visible: card.code !== ""; icon: copied.running ? "check" : "content_copy"; text: copied.running ? "Copied" : "Copy " + card.code
                    // through its input: a program's arguments can be read by others on the computer. --sensitive keeps it out of clipboard lists
                    onClicked: { copier.text = Rules.bare(card.code); copier.running = true; copied.restart() }
                    Timer { id: copied; interval: 1600 }
                    Process { id: copier; property string text; command: ["wl-copy", "--sensitive"]; stdinEnabled: true; onStarted: { write(text); stdinEnabled = false } onExited: stdinEnabled = true }
                }
                Pill { visible: card.answers && !card.typing; icon: "reply"; text: "Reply"; onClicked: Notifs.type(card.n) }
                Repeater {
                    model: card.opens && card.n ? card.n.actions.filter(a => a !== card.opens) : card.n?.actions ?? []
                    Rectangle {
                        required property var modelData
                        implicitWidth: al.implicitWidth + 22; implicitHeight: 28; radius: Theme.r(14)
                        color: am.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.18)
                        Label { id: al; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: Theme.px(12)
                                color: am.containsMouse ? Theme.accentFg : Theme.text }
                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: parent.modelData.invoke() }
                    }
                }
            }
            Loader {
                Layout.fillWidth: true; Layout.topMargin: 4
                active: card.typing; visible: active
                sourceComponent: Rectangle {
                    implicitHeight: 34; radius: Theme.r(17); color: Theme.alpha(Theme.text, 0.08); border.width: 1; border.color: Theme.alpha(Theme.accent, 0.6)
                    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: answer.forceActiveFocus() }
                    TextInput {
                        id: answer
                        anchors { fill: parent; leftMargin: 14; rightMargin: 38 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 2000
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.px(13); selectionColor: Theme.accent; selectedTextColor: Theme.accentFg
                        text: Notifs.draft; onTextEdited: Notifs.draft = text
                        Component.onCompleted: forceActiveFocus()
                        onAccepted: Notifs.send()
                        Keys.onEscapePressed: Notifs.typing = null
                        Label { visible: !answer.text; anchors.fill: parent; text: Schema.str(card.n?.inlineReplyPlaceholder ?? "", 60) || "Write a reply"; color: Theme.muted }
                    }
                    Icon {
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        name: "send"; size: 18; filled: true; color: answer.text.trim() ? Theme.accent : Theme.muted
                        MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.send() }
                    }
                }
            }
        }
    }
}
