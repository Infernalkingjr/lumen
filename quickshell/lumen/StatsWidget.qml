import QtQuick
import QtQuick.Layouts

ColumnLayout {
    spacing: 12
    WidgetTitle { icon: "monitoring"; text: "System"; Layout.fillWidth: true }
    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: [
                { label: "Processor", value: Stats.cpu, text: Stats.cpuText, tone: Theme.accent },
                { label: "Memory", value: Stats.mem, text: Stats.memText, tone: Theme.accent2 },
                { label: "Heat", value: Stats.temp / 100, text: Stats.tempText, tone: Stats.heat }
            ]
            ColumnLayout {
                id: g
                required property var modelData
                Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999
                spacing: 6
                Ring { Layout.alignment: Qt.AlignHCenter; size: 56; line: 5; value: g.modelData.value; color: g.modelData.tone
                       Label { anchors.centerIn: parent; text: g.modelData.text; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } } }
                Label { Layout.alignment: Qt.AlignHCenter; text: g.modelData.label; font.pixelSize: 11; color: Theme.subtext }
            }
        }
    }
}
