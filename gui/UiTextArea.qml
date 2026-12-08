import QtQuick
import QtQuick.Templates as T
import Transcribe

T.TextArea {
    id: control
    implicitWidth: 200; implicitHeight: Math.max(96, contentHeight + topPadding + bottomPadding)
    padding: UiStyle.spaceLg; font.pixelSize: UiStyle.bodyMediumSize
    color: UiStyle.colors.onSurface; selectionColor: UiStyle.colors.primary; selectedTextColor: UiStyle.colors.onPrimary
    background: Rectangle {
        radius: UiStyle.radiusLg; color: UiStyle.colors.surface
        border.width: control.activeFocus ? 2 : 0; border.color: UiStyle.colors.primary
        Text {
            x: control.leftPadding; y: control.topPadding
            width: control.width - control.leftPadding - control.rightPadding
            visible: control.text.length === 0
            text: control.placeholderText; color: UiStyle.colors.onSurfaceVariant
            font: control.font; wrapMode: Text.WordWrap
        }
    }
}
