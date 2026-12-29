import QtQuick
import ".."

BarBit {
    icon: "mail"; tint: Theme.magenta
    text: Feeds.letters !== null && Feeds.unread > 0 ? Math.min(Feeds.unread, 99) + (Feeds.unread > 99 ? "+" : "") : ""
    taps: true; onTapped: Feeds.open("mail", null)
}
