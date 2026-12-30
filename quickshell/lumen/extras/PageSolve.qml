import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "MathRules.js" as Maths

// An equation, solved step by step. What it can't do it says
ColumnLayout {
    id: p
    readonly property var r: Maths.solve(School.sum)
    spacing: 12
    ToolHead { title: "Equations, step by step"; about: "One letter up to x², two equations with two letters, and sums with fractions" }
    Entry { id: line; Layout.fillWidth: true; implicitHeight: 46; size: 17; most: 200; focus: true; hint: "3(x − 2) = x + 4"; onTyped: t => School.sum = t; Component.onCompleted: { text = School.sum; input.forceActiveFocus() } Connections { target: School; function onSumChanged() { if (line.text !== School.sum) line.text = School.sum } } }
    Flow {
        visible: !line.text; Layout.fillWidth: true; spacing: 6
        Repeater { model: ["2x + 3 = 11", "x/2 + 1/3 = 5/6", "x^2 - 5x + 6 = 0", "x^2 - 4x + 1 = 0", "2x + 3y = 12, 4x - y = 10", "3/4 + 5/6"]; PillButton { required property string modelData; implicitHeight: 30; text: modelData; onClicked: School.sum = modelData } }
    }
    Label { visible: !!p.r?.error; text: p.r?.error ?? ""; color: Theme.yellow; wrapMode: Text.Wrap; Layout.fillWidth: true; font.pixelSize: Theme.px(14) }
    Flickable {
        visible: !!p.r && !p.r.error; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: parent.width; spacing: 0
            Repeater {
                model: p.r?.read ? [{ say: "Read as", math: p.r.read.join("\n") }].concat(p.r.steps) : []
                RowLayout {
                    id: step
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true; Layout.bottomMargin: 14; spacing: 14
                    Rectangle { Layout.alignment: Qt.AlignTop; implicitWidth: 24; implicitHeight: 24; radius: Theme.r(12); color: Theme.alpha(Theme.accent, step.index ? 0.2 : 0); Label { anchors.centerIn: parent; text: step.index || ""; color: Theme.accent; font.pixelSize: Theme.px(11); font.weight: Font.Bold } }
                    ColumnLayout {
                        spacing: 3; Layout.fillWidth: true
                        Label { text: step.modelData.say; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true; wrapMode: Text.Wrap; Layout.topMargin: 4 }
                        Label { text: step.modelData.math; font.pixelSize: Theme.px(18); font.weight: Font.Medium; Layout.fillWidth: true; wrapMode: Text.Wrap; lineHeight: 1.25 }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: ans.implicitHeight + 30; radius: Theme.r(18); color: Theme.alpha(Theme.accent, 0.13)
                ColumnLayout {
                    id: ans
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 18 } spacing: 4
                    Repeater { model: p.r?.answer ?? []; Label { required property string modelData; text: modelData; font.pixelSize: Theme.px(20); font.weight: Font.Bold; Layout.fillWidth: true; wrapMode: Text.Wrap } }
                    Label { visible: text !== ""; text: p.r?.check ?? ""; color: Theme.subtext; font.pixelSize: Theme.px(12); Layout.fillWidth: true; wrapMode: Text.Wrap; Layout.topMargin: 4 }
                }
                IconButton { anchors { right: parent.right; top: parent.top; margins: 10 } icon: "content_copy"; onClicked: Quickshell.clipboardText = p.r.answer.join("\n") }
            }
        }
    }
    Item { visible: !p.r || !!p.r.error; Layout.fillHeight: true }
}
