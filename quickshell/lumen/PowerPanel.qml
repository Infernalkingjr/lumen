import QtQuick
import QtQuick.Layouts

// Lock / sleep / log out / restart / shut down. Lives inside the island.
Item {
        id: ov
        implicitWidth: row.implicitWidth + 40
        implicitHeight: 158
        property int sel: 0
        readonly property var actions: [
            { icon: "lock", label: "Lock" },
            { icon: "bedtime", label: "Sleep", cmd: "systemctl suspend" },
            { icon: "logout", label: "Log out", cmd: "hyprctl dispatch 'hl.dsp.exit()'" },
            { icon: "restart_alt", label: "Restart", cmd: "systemctl reboot" },
            { icon: "power_settings_new", label: "Shut down", cmd: "systemctl poweroff" }
        ]
        function go(i) { if (i === 0) { Lumen.lock(); return } Lumen.close(); Lumen.exec(actions[i].cmd) }

        Item {
            anchors.fill: parent
            focus: true
            Component.onCompleted: forceActiveFocus()
            Keys.onLeftPressed: ov.sel = (ov.sel + 4) % 5
            Keys.onRightPressed: ov.sel = (ov.sel + 1) % 5
            Keys.onTabPressed: ov.sel = (ov.sel + 1) % 5
            Keys.onReturnPressed: ov.go(ov.sel)
            Keys.onPressed: e => { const n = e.key - Qt.Key_1; if (n >= 0 && n < 5) ov.go(n) }

            RowLayout {
                id: row
                anchors.centerIn: parent
                spacing: 14
                Repeater {
                    model: ov.actions
                    Rectangle {
                        id: btn
                        required property var modelData
                        required property int index
                        readonly property bool hot: ov.sel === index
                        implicitWidth: 104; implicitHeight: 118
                        radius: Theme.radius
                        color: hot ? (index === 4 ? Theme.red : Theme.accent) : Theme.alpha(Theme.text, 0.06)
                        Behavior on color { ColorAnimation { duration: Theme.anim } }
                        scale: ma.pressed ? 0.94 : hot ? 1.04 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutBack } }
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 10
                            Icon { name: btn.modelData.icon; size: 34; filled: btn.hot; Layout.alignment: Qt.AlignHCenter
                                   color: btn.hot ? Theme.accentFg : Theme.text }
                            Label { text: btn.modelData.label; Layout.alignment: Qt.AlignHCenter
                                    color: btn.hot ? Theme.accentFg : Theme.subtext }
                        }
                        MouseArea {
                            id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onEntered: ov.sel = btn.index
                            onClicked: ov.go(btn.index)
                        }
                    }
                }
            }
        }
    }
