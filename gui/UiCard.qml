import QtQuick
import QtQuick.Controls
import Transcribe

Pane {
    id: card
    property color fillColor: UiStyle.colors.surfaceContainer
    property real cornerRadius: UiStyle.radiusLg
    padding: UiStyle.spaceLg
    background: Rectangle { radius: card.cornerRadius; color: card.fillColor }
}
