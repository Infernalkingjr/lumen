import QtQuick

Text {
    textFormat: Text.PlainText // titles come from other apps: never read them as markup
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.px(13)
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
