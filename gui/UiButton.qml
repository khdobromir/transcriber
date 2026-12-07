import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import Transcribe

T.Button {
    id: control
    property int symbol: -1
    property bool joinLeft: false
    property bool joinRight: false
    implicitWidth: Math.max(48, contentItem.implicitWidth + 2 * UiStyle.spaceLg)
    implicitHeight: UiStyle.buttonHeight
    padding: UiStyle.spaceMd
    font.pixelSize: UiStyle.labelLargeSize
    font.weight: UiStyle.labelLargeWeight
    font.variableAxes: ({ wght: UiStyle.labelLargeWeight })
    hoverEnabled: true
    readonly property bool animateFeedback: visible && enabled && !UiStyle.reducedMotion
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
        readonly property bool connected: control.joinLeft || control.joinRight
        readonly property real selectedRadius: connected ? pillRadius : Math.min(pillRadius, UiStyle.radiusLg)
        readonly property real innerRadius: connected ? radiusFor(Math.min(pillRadius, UiStyle.radiusSm)) : radius
        property real pressProgress: control.down ? 1 : 0
        property real selectionProgress: control.checked ? 1 : 0
        function radiusFor(corner: real): real {
            const selection = control.animateFeedback ? selectionProgress : (control.checked ? 1 : 0)
            const press = control.animateFeedback ? pressProgress : (control.down ? 1 : 0)
            const rest = corner + selection * (selectedRadius - corner)
            return Math.max(0, Math.min(pillRadius, rest + press * (pressedRadius - rest)))
        }
        radius: radiusFor(pillRadius)
        topLeftRadius: control.joinLeft ? innerRadius : radius
        bottomLeftRadius: topLeftRadius
        topRightRadius: control.joinRight ? innerRadius : radius
        bottomRightRadius: topRightRadius
        Behavior on pressProgress {
            enabled: control.animateFeedback
            NumberAnimation {
                duration: UiStyle.pressDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: UiStyle.fastSpatial
            }
        }
        Behavior on selectionProgress {
            enabled: control.animateFeedback
            NumberAnimation {
                duration: UiStyle.selectionDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: UiStyle.fastSpatial
            }
        }
        color: control.highlighted ? UiStyle.colors.primary : control.checked ? UiStyle.colors.secondaryContainer : control.flat ? "transparent" : UiStyle.colors.surfaceContainerHigh
        opacity: control.enabled ? 1 : 0.45
        border.width: control.visualFocus ? 2 : 0
        border.color: control.highlighted ? UiStyle.colors.onPrimary : UiStyle.colors.primary
        Rectangle {
            readonly property real layerOpacity: control.down ? 0.12 : control.hovered ? 0.08 : 0
            property real animatedOpacity: layerOpacity
            anchors.fill: parent; radius: shape.radius; color: control.ink
            topLeftRadius: shape.topLeftRadius
            bottomLeftRadius: shape.bottomLeftRadius
            topRightRadius: shape.topRightRadius
            bottomRightRadius: shape.bottomRightRadius
            opacity: control.animateFeedback ? animatedOpacity : layerOpacity
            Behavior on animatedOpacity {
                enabled: control.animateFeedback
                NumberAnimation {
                    duration: control.down ? UiStyle.pressDuration : UiStyle.hoverDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: UiStyle.fastEffects
                }
            }
        }
    }
}
