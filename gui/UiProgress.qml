import QtQuick
import QtQuick.Templates as T
import Transcribe

T.ProgressBar {
    id: control
    property bool animated: true
    readonly property bool animateProgress: animated && visible && enabled && !UiStyle.reducedMotion
        && Window.visibility !== Window.Hidden && Window.visibility !== Window.Minimized
    implicitWidth: 160
    implicitHeight: UiStyle.progressHeight

    contentItem: Item {
        id: bar
        readonly property bool sweeping: control.animateProgress && control.indeterminate
        property real phase: 0
        property real easedPosition: control.position
        readonly property real staticMarkWidth: Math.min(width, 3 * height)
        readonly property real sweepStart: width * (1.24 * phase - 0.24)
        readonly property real sweepWidth: width * (0.12 + 0.18 * Math.sin(Math.PI * phase))
        readonly property real start: !control.indeterminate ? 0
            : sweeping ? Math.max(0, sweepStart) : (width - staticMarkWidth) / 2
        readonly property real end: !control.indeterminate
            ? width * (control.animateProgress ? easedPosition : control.position)
            : sweeping ? Math.max(0, Math.min(width, sweepStart + sweepWidth)) : start + staticMarkWidth
        readonly property real gap: indicator.width > 0 ? UiStyle.progressGap : 0

        transform: Scale { origin.x: bar.width / 2; xScale: control.mirrored ? -1 : 1 }

        NumberAnimation on phase {
            from: 0
            to: 1
            duration: UiStyle.progressSweepDuration
            loops: Animation.Infinite
            running: bar.sweeping
        }
        Behavior on easedPosition {
            enabled: control.animateProgress && !control.indeterminate
            NumberAnimation {
                duration: UiStyle.pressDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: UiStyle.fastEffects
            }
        }
        Rectangle {
            width: Math.max(0, bar.start - bar.gap)
            height: bar.height
            radius: height / 2
            color: UiStyle.colors.secondaryContainer
        }
        Rectangle {
            id: remaining
            x: Math.min(bar.width, bar.end + bar.gap)
            width: bar.width - x
            height: bar.height
            radius: height / 2
            color: UiStyle.colors.secondaryContainer
        }
        Rectangle {
            id: indicator
            objectName: "progressIndicator"
            x: bar.start
            width: bar.end - x
            height: bar.height
            radius: height / 2
            color: UiStyle.colors.primary
        }
        Rectangle {
            visible: !control.indeterminate && remaining.width >= width
            x: bar.width - width
            y: (bar.height - height) / 2
            width: UiStyle.progressStopSize
            height: width
            radius: width / 2
            color: UiStyle.colors.primary
        }
    }
}
