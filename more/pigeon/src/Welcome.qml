import QtQuick
import QtQuick.Layouts

// The first thing someone sees: signing in, then whether AI may sort the mail. Covers the window until it's done.
Rectangle {
    id: welcome
    objectName: "welcome"
    property bool busy: false
    property string problem: ""
    property bool later: false       // "Not now": the pages that need no account still work
    readonly property bool asksAi: win.known && win.account.address !== "" && !win.account.ai.asked && win.account.ai.list.length > 0
    readonly property bool asksIn: win.known && win.account.address === "" && !later
    property string pick: win.account.ai.use
    color: win.sheet
    visible: asksIn || asksAi
    onAsksAiChanged: problem = ""
    onVisibleChanged: if (asksIn) address.forceActiveFocus(); else if (!visible) win.letGo()

    function signIn() {
        if (busy) return
        if (!address.text.trim()) { address.forceActiveFocus(); return }
        if (!password.text) { password.forceActiveFocus(); return }
        busy = true; problem = ""
        core.call("me.sign_in", { address: address.text, password: password.text }, (r, e) => {
            busy = false
            if (e) { problem = translator.say(e); return }
            password.text = ""
            core.startOver()    // every part of Pigeon starts with the new account
        })
    }
    function answer(on) {
        if (busy) return
        busy = true; problem = ""
        core.call("me.use_ai", { on: on, which: pick }, (r, e) => {
            busy = false
            if (e) { problem = translator.say(e); return }
            win.account = r
            if (on) win.sortMail()
        })
    }
    MouseArea { anchors.fill: parent; hoverEnabled: true }     // nothing behind it can be pressed

    component Step: RowLayout {
        property int n
        property string text
        Layout.fillWidth: true
        spacing: 12
        Text { Layout.alignment: Qt.AlignTop; Layout.preferredWidth: 14; text: parent.n; color: win.soft; font.pixelSize: 14 }
        Text { Layout.fillWidth: true; text: parent.text; textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
    }

    ColumnLayout {
        visible: welcome.asksIn
        anchors.centerIn: parent
        width: Math.min(400, parent.width - 48)
        spacing: 10
        Text { text: qsTr("Sign in to Gmail"); color: win.ink; font.pixelSize: 24; font.weight: Font.DemiBold }
        Text { Layout.fillWidth: true; Layout.bottomMargin: 8; text: qsTr("Pigeon uses an app password, a separate one that Google makes for one app. It's kept in this computer's keyring and only sent to Google."); color: win.soft; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
        Step { n: 1; text: qsTr("Turn on 2-Step Verification in your Google account, if it isn't on yet.") }
        Step { n: 2; text: qsTr("Make an app password. Any name works, such as Pigeon.") }
        Step { n: 3; text: qsTr("Copy the 16 letters into the second box here.") }
        RowLayout {
            Layout.topMargin: 2; Layout.bottomMargin: 8
            spacing: 8
            Btn { text: qsTr("2-Step Verification"); onClicked: core.openLink("https://myaccount.google.com/signinoptions/twosv") }
            Btn { text: qsTr("App passwords"); onClicked: core.openLink("https://myaccount.google.com/apppasswords") }
        }
        Field { id: address; objectName: "signInAddress"; Layout.fillWidth: true; implicitHeight: 42; placeholderText: qsTr("Your Gmail address"); inputMethodHints: Qt.ImhEmailCharactersOnly; onAccepted: password.forceActiveFocus() }
        Field { id: password; objectName: "signInPassword"; Layout.fillWidth: true; implicitHeight: 42; placeholderText: qsTr("App password"); echoMode: TextInput.Password; onAccepted: welcome.signIn() }
        Text { objectName: "signInProblem"; Layout.fillWidth: true; visible: text !== ""; text: welcome.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
        RowLayout {
            Layout.topMargin: 6
            spacing: 8
            Btn { objectName: "signIn"; primary: true; enabled: !welcome.busy; text: welcome.busy ? qsTr("Signing in…") : qsTr("Sign in"); onClicked: welcome.signIn() }
            Btn { objectName: "signInLater"; quiet: true; text: qsTr("Not now"); onClicked: { welcome.later = true; win.view = "todo" } }
        }
        Text { Layout.fillWidth: true; Layout.topMargin: 6; text: qsTr("School and work accounts often don't allow app passwords. Then Google says the page isn't available."); color: win.soft; font.pixelSize: 12; lineHeight: 1.15; wrapMode: Text.Wrap }
    }

    ColumnLayout {
        visible: welcome.asksAi && !welcome.asksIn
        anchors.centerIn: parent
        width: Math.min(400, parent.width - 48)
        spacing: 10
        Text { text: qsTr("Sort your mail with AI?"); color: win.ink; font.pixelSize: 24; font.weight: Font.DemiBold }
        Text { Layout.fillWidth: true; text: qsTr("It puts a tag on each sender, such as News or Shopping, and finds emails you describe."); color: win.ink; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
        Text { Layout.fillWidth: true; Layout.bottomMargin: 6; text: qsTr("For that it gets names, addresses, dates and subject lines, and what you type in AI search. Never the emails themselves."); color: win.soft; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
        AiPicker { Layout.fillWidth: true; use: welcome.pick; onPicked: id => welcome.pick = id }
        Text { Layout.fillWidth: true; visible: text !== ""; text: welcome.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
        RowLayout {
            Layout.topMargin: 8
            spacing: 8
            Btn { objectName: "aiYes"; primary: true; enabled: !welcome.busy; text: qsTr("Turn it on"); onClicked: welcome.answer(true) }
            Btn { objectName: "aiNo"; quiet: true; enabled: !welcome.busy; text: qsTr("No thanks"); onClicked: welcome.answer(false) }
        }
        Text { text: qsTr("You can change this later with the gear next to Tags."); color: win.soft; font.pixelSize: 12 }
    }
}
