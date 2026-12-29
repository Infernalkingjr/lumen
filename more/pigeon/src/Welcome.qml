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
    property bool another: false     // from the settings: a different account, while the one there stays until it works
    readonly property bool asksIn: win.known && (another || win.account.address === "" && !later)
    readonly property bool hasGoogle: win.account.google === true
    property bool byPassword: false
    property bool waiting: false     // Google's window is open
    property var found: []
    property string pick: win.account.ai.use
    color: win.sheet
    visible: asksIn || asksAi
    onAsksAiChanged: problem = ""
    onAsksInChanged: if (asksIn && hasGoogle) look(false)
    onVisibleChanged: if (asksIn && (byPassword || !hasGoogle)) address.forceActiveFocus(); else if (asksIn) welcome.forceActiveFocus(); else if (!visible) win.letGo()

    function look(show) {
        core.call("me.find_google", { show: show }, (r, e) => {
            if (e) { problem = translator.say(e); waiting = false; return }
            // The one that was just added is the one that's wanted.
            const fresh = waiting && !show ? r.accounts.filter(a => !found.some(f => f.id === a.id)) : []
            found = r.accounts
            if (show) waiting = true
            else if (fresh.length === 1 && !busy) use(fresh[0].id)
        })
    }
    function use(id) {
        if (busy) return
        busy = true; problem = ""
        core.call("me.use_google", { id: id }, (r, e) => {
            busy = false; waiting = false
            if (e) { problem = translator.say(e); return }
            core.startOver()
        })
    }
    Timer { interval: 2000; repeat: true; running: welcome.waiting && welcome.asksIn && !welcome.busy; onTriggered: welcome.look(false) }
    // The browser may be in another account, such as a school's. A password made there doesn't work for this address.
    function google(page) {
        const who = address.text.trim()
        core.openLink(who ? "https://accounts.google.com/AccountChooser?Email=" + encodeURIComponent(who) + "&continue=" + encodeURIComponent(page) : page)
    }
    function leave() { waiting = false; problem = ""; if (another) another = false; else { later = true; win.view = "todo" } }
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
        // Google's own page
        ColumnLayout {
            visible: welcome.hasGoogle && !welcome.byPassword
            Layout.fillWidth: true
            spacing: 10
            Text { Layout.fillWidth: true; Layout.bottomMargin: 6; text: welcome.waiting ? qsTr("In the window that opened, choose Google and sign in. Then come back here.") : qsTr("You sign in on Google's own page, and Pigeon never sees your password. Google calls it GNOME, the program that keeps the sign-in."); color: win.soft; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
            Repeater {
                model: welcome.found
                Btn { required property var modelData; objectName: "useGoogle"; primary: true; enabled: !welcome.busy; text: qsTr("Use %1").arg(modelData.address); onClicked: welcome.use(modelData.id) }
            }
            Btn { objectName: "google"; primary: welcome.found.length === 0; enabled: !welcome.busy; text: welcome.busy ? qsTr("Signing in…") : welcome.found.length ? qsTr("Another Google account") : qsTr("Sign in with Google"); onClicked: { welcome.problem = ""; welcome.look(true) } }
            Text { Layout.fillWidth: true; visible: text !== ""; text: welcome.byPassword ? "" : welcome.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
            RowLayout {
                Layout.topMargin: 6
                spacing: 8
                Btn { objectName: "byPassword"; text: qsTr("Use an app password"); onClicked: { welcome.problem = ""; welcome.waiting = false; welcome.byPassword = true; address.forceActiveFocus() } }
                Btn { quiet: true; text: welcome.another ? qsTr("Cancel") : qsTr("Not now"); onClicked: welcome.leave() }
            }
        }
        ColumnLayout {
        visible: !welcome.hasGoogle || welcome.byPassword
        Layout.fillWidth: true
        spacing: 10
        Text { Layout.fillWidth: true; Layout.bottomMargin: 8; text: qsTr("Pigeon uses an app password, a separate one that Google makes for one app. It's kept in this computer's keyring and only sent to Google."); color: win.soft; font.pixelSize: 14; lineHeight: 1.15; wrapMode: Text.Wrap }
        Field { id: address; objectName: "signInAddress"; Layout.fillWidth: true; Layout.bottomMargin: 6; implicitHeight: 42; placeholderText: qsTr("Your Gmail address"); inputMethodHints: Qt.ImhEmailCharactersOnly; onAccepted: password.forceActiveFocus() }
        Step { n: 1; text: qsTr("Turn on 2-Step Verification in your Google account, if it isn't on yet. A phone number is enough, no QR code needed.") }
        Step { n: 2; text: qsTr("Make an app password. Any name works, such as Pigeon. Check at the top right that Google shows the account you typed above, not another one.") }
        Step { n: 3; text: qsTr("Copy the 16 letters into the box below.") }
        RowLayout {
            Layout.topMargin: 2; Layout.bottomMargin: 8
            spacing: 8
            Btn { text: qsTr("2-Step Verification"); onClicked: welcome.google("https://myaccount.google.com/signinoptions/twosv") }
            Btn { text: qsTr("App passwords"); onClicked: welcome.google("https://myaccount.google.com/apppasswords") }
        }
        Field { id: password; objectName: "signInPassword"; Layout.fillWidth: true; implicitHeight: 42; placeholderText: qsTr("App password"); echoMode: TextInput.Password; onAccepted: welcome.signIn() }
        Text { objectName: "signInProblem"; Layout.fillWidth: true; visible: text !== ""; text: welcome.problem; textFormat: Text.PlainText; color: win.warn; font.pixelSize: 13; wrapMode: Text.Wrap }
        RowLayout {
            Layout.topMargin: 6
            spacing: 8
            Btn { objectName: "signIn"; primary: true; enabled: !welcome.busy; text: welcome.busy ? qsTr("Signing in…") : qsTr("Sign in"); onClicked: welcome.signIn() }
            Btn { objectName: "signInLater"; quiet: true; text: welcome.another ? qsTr("Cancel") : qsTr("Not now"); onClicked: welcome.leave() }
            Btn { visible: welcome.hasGoogle; quiet: true; text: qsTr("Back"); onClicked: { welcome.problem = ""; welcome.byPassword = false } }
        }
        Text { Layout.fillWidth: true; Layout.topMargin: 6; text: qsTr("School and work accounts often don't allow app passwords. Then Google says the page isn't available."); color: win.soft; font.pixelSize: 12; lineHeight: 1.15; wrapMode: Text.Wrap }
        }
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
