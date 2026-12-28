import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: w
    spacing: 10
    signal typing(bool on)
    WidgetTitle { icon: "partly_cloudy_day"; text: Weather.place || "Weather"; Layout.fillWidth: true }
    AddBox { visible: !Weather.town; hint: "Which town?"; Layout.fillWidth: true; onAdd: t => Desktop.setTown(t); onTyping: on => w.typing(on) }
    WeatherNote { Layout.fillWidth: true }
    RowLayout {
        visible: Weather.ready
        spacing: 12
        Icon { name: Weather.icon(Weather.now?.sky ?? "", Weather.night); size: 38; filled: true; color: Weather.tone(Weather.now?.sky ?? "") }
        Label { text: Weather.temp; font.family: Theme.big; font.pixelSize: Theme.bigPx(34); font.weight: Font.Bold }
        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            Label { text: Weather.sky; font.weight: Font.Medium; Layout.fillWidth: true }
            Label { text: Weather.range(0); color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true }
        }
    }
    RowLayout {
        visible: Weather.ready
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: Weather.days.slice(1, 6).length
            ColumnLayout {
                id: d
                required property int index
                readonly property var day: Weather.days[index + 1]
                Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.maximumWidth: 999
                spacing: 3
                Label { text: Weather.dayName(d.index + 1); color: Theme.subtext; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }
                Icon { name: Weather.icon(d.day?.sky ?? ""); size: 20; filled: true; color: Weather.tone(d.day?.sky ?? ""); Layout.alignment: Qt.AlignHCenter }
                Label { text: Weather.deg(d.day?.high ?? 0); font.weight: Font.DemiBold; font.pixelSize: 12; Layout.alignment: Qt.AlignHCenter }
            }
        }
    }
}
