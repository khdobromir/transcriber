import QtQuick
import QtQuick.Templates as T
import Transcribe

T.Switch {
    id: control
    implicitWidth: implicitContentWidth + 72; implicitHeight: 48
    leftPadding: 68; font.pixelSize: 14; hoverEnabled: true
    readonly property bool animateFeedback: visible && enabled && !UiStyle.reducedMotion
    indicator: Rectangle {
        width: 52; height: 32; x: 4; y: (control.height - height) / 2; radius: 16
        color: control.checked ? UiStyle.colors.primary : UiStyle.colors.surfaceContainerHigh
        border.width: control.visualFocus ? 3 : 1; border.color: control.checked ? UiStyle.colors.primary : UiStyle.colors.outline
        opacity: control.enabled ? 1 : 0.45
        Rectangle {
            readonly property real scaleTarget: control.down ? 1.15 : control.checked ? 1 : 0.67
            property real animatedScale: scaleTarget
            property real animatedPosition: control.visualPosition
            width: 24; height: 24; radius: 12; y: 4
            x: 4 + 20 * (control.animateFeedback && !control.down ? Math.max(0, Math.min(1, animatedPosition)) : control.visualPosition)
            scale: control.animateFeedback ? animatedScale : scaleTarget
            color: control.checked ? UiStyle.colors.onPrimary : UiStyle.colors.outline
            Behavior on animatedPosition {
                enabled: control.animateFeedback && !control.down
                NumberAnimation {
                    duration: UiStyle.selectionDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: UiStyle.fastSpatial
                }
            }
            Behavior on animatedScale {
                enabled: control.animateFeedback
                NumberAnimation {
                    duration: UiStyle.pressDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: UiStyle.fastSpatial
                }
            }
        }
    }
    contentItem: Text { text: control.text; font: control.font; color: UiStyle.colors.onSurface; opacity: control.enabled ? 1 : 0.45; verticalAlignment: Text.AlignVCenter; wrapMode: Text.WordWrap }
}
