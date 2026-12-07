import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import Transcribe

T.Button {
    id: control
    property int symbol: -1
    implicitWidth: Math.max(48, contentItem.implicitWidth + 2 * UiStyle.spaceLg)
    implicitHeight: UiStyle.buttonHeight
    padding: UiStyle.spaceMd
    font.pixelSize: UiStyle.labelLargeSize
    font.weight: UiStyle.labelLargeWeight
    font.variableAxes: ({ wght: UiStyle.labelLargeWeight })
    hoverEnabled: true
    readonly property color ink: highlighted ? UiStyle.colors.onPrimary
        : checked ? UiStyle.colors.onSecondaryContainer : UiStyle.colors.onSurface
    contentItem: RowLayout {
        spacing: control.text.length > 0 && control.symbol >= 0 ? UiStyle.spaceMd : 0
        Item { Layout.fillWidth: true }
        UiIcon { visible: control.symbol >= 0; symbol: control.symbol; color: control.ink; opacity: control.enabled ? 1 : 0.45; Layout.preferredWidth: 24; Layout.preferredHeight: 24 }
        Text {
            text: control.text; font: control.font; color: control.ink
            visible: control.text.length > 0; opacity: control.enabled ? 1 : 0.45
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight; textFormat: Text.PlainText
        }
        Item { Layout.fillWidth: true }
    }
    background: Rectangle {
        id: shape
        readonly property real pillRadius: Math.min(width, height) / 2
        readonly property real pressedRadius: Math.min(pillRadius,
            height >= UiStyle.primaryButtonHeight ? UiStyle.radiusMd : UiStyle.radiusSm)
        property real pressProgress: control.down ? 1 : 0
        radius: {
            const progress = UiStyle.reducedMotion ? (control.down ? 1 : 0) : pressProgress
            return pillRadius + progress * (pressedRadius - pillRadius)
        }
        Behavior on pressProgress {
            enabled: !UiStyle.reducedMotion && control.visible
            NumberAnimation { duration: UiStyle.pressDuration; easing.type: Easing.OutCubic }
        }
        color: control.highlighted ? UiStyle.colors.primary : control.checked ? UiStyle.colors.secondaryContainer : control.flat ? "transparent" : UiStyle.colors.surfaceContainerHigh
        opacity: control.enabled ? 1 : 0.45
        border.width: control.visualFocus ? 2 : 0
        border.color: control.highlighted ? UiStyle.colors.onPrimary : UiStyle.colors.primary
        Rectangle {
            anchors.fill: parent; radius: shape.radius; color: control.ink
            opacity: control.down ? 0.12 : control.hovered ? 0.08 : 0
            Behavior on opacity {
                NumberAnimation { duration: control.down ? UiStyle.pressDuration : UiStyle.hoverDuration }
            }
        }
    }
}
