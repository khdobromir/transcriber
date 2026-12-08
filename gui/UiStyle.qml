pragma Singleton
import QtQuick
import Transcribe

QtObject {
    property ThemeController controller: null
    readonly property FontLoader textFont: FontLoader { source: "qrc:/fonts/RobotoFlex.ttf" }
    readonly property FontLoader symbolFont: FontLoader { source: "qrc:/fonts/MaterialSymbolsRounded.ttf" }
    readonly property var colors: controller ? controller.colors : ({
        surface: "#141218", onSurface: "#e6e0e9", surfaceContainerLow: "#1d1b20",
        surfaceContainer: "#211f26", surfaceContainerHigh: "#2b2930", onSurfaceVariant: "#cac4d0",
        primary: "#d0bcff", onPrimary: "#381e72", primaryContainer: "#4f378b", onPrimaryContainer: "#eaddff",
        secondary: "#ccc2dc", onSecondary: "#332d41", secondaryContainer: "#4a4458", onSecondaryContainer: "#e8def8",
        outline: "#938f99", outlineVariant: "#49454f", error: "#f2b8b5", onError: "#601410",
        errorContainer: "#8c1d18", onErrorContainer: "#f9dedc"
    })

    // Logical pixels from DESIGN.md.
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16
    readonly property int spaceXl: 24
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 16
    readonly property int radiusXl: 28
    readonly property int headlineSize: 28
    readonly property int titleLargeSize: 22
    readonly property int titleLargeWeight: 600
    readonly property int titleMediumSize: 16
    readonly property int titleMediumWeight: 550
    readonly property int bodyMediumSize: 14
    readonly property int bodySmallSize: 12
    readonly property int labelLargeSize: 14
    readonly property int labelLargeWeight: 550
    readonly property int transcriptSize: 16
    readonly property int buttonHeight: 44
    readonly property int primaryButtonHeight: 56
    readonly property int fieldHeight: 48
    readonly property int connectedGap: 2
    readonly property int progressHeight: 6
    readonly property int progressGap: 4
    readonly property int progressStopSize: 4

    readonly property bool reducedMotion: controller ? controller.reducedMotion : false
    readonly property int hoverDuration: 100
    readonly property int pressDuration: 120
    readonly property int selectionDuration: 240
    readonly property int progressSweepDuration: 1400
    // Material's fast spring curves with desktop durations from DESIGN.md.
    // Qt 6.8 exposes easing.bezierCurve as QVariantList.
    readonly property var fastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1]
    readonly property var fastEffects: [0.31, 0.94, 0.34, 1, 1, 1]
}
