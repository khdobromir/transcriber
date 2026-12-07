import QtQuick
import Transcribe

Text {
    id: icon
    required property int symbol
    // Subject, History, Layers and Settings in navigation order.
    text: UiStyle.symbolFont.status === FontLoader.Ready ? "\ue8d2\ue8b3\ue53b\ue8b8".charAt(icon.symbol) : ""
    font.family: UiStyle.symbolFont.name
    font.pixelSize: 24
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Accessible.ignored: true
}
