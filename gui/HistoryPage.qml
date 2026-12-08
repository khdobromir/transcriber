pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Transcribe

ColumnLayout {
    id: page
    required property Backend backend
    signal openTranscript()
    spacing: UiStyle.spaceMd

    RowLayout {
        Label {
            text: qsTr("Сохранённые результаты")
            font.pixelSize: UiStyle.titleMediumSize
            font.variableAxes: ({ wght: UiStyle.titleMediumWeight })
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        UiButton { text: qsTr("Обновить"); onClicked: page.backend.refreshHistory() }
    }
    UiStatus {
        text: page.backend.historyError
        failure: true
        visible: text.length > 0
        Layout.fillWidth: true
    }
    ListView {
        id: historyList
        objectName: "historyList"
        Layout.fillWidth: true
        Layout.fillHeight: true
        activeFocusOnTab: activeFocus || count > 0
        keyNavigationEnabled: count > 0
        highlightMoveDuration: UiStyle.reducedMotion ? 0 : -1
        onActiveFocusChanged: if (activeFocus && currentIndex < 0 && count > 0) currentIndex = 0
        clip: true
        model: page.backend.history
        spacing: UiStyle.spaceXs
        Accessible.role: Accessible.List
        Accessible.name: qsTr("Сохранённые результаты")
        ScrollBar.vertical: ScrollBar {}

        delegate: ItemDelegate {
            id: historyItem
            required property int index
            required property string title
            required property string status
            required property string modelName
            required property string directory
            required property string date
            required property bool available

            readonly property string dateLabel: date.length > 0
                ? new Date(date).toLocaleString(page.backend.language ? Qt.locale(page.backend.language.effectiveLanguage) : Qt.locale(), Locale.ShortFormat) : ""
            readonly property string statusLabel: available ? status : qsTr("Результат недоступен")
            readonly property string metadata: [modelName, dateLabel].filter(value => value.length > 0).join(" · ")
            readonly property color ink: highlighted ? UiStyle.colors.onSecondaryContainer
                : available ? UiStyle.colors.onSurface : UiStyle.colors.onSurfaceVariant

            width: historyList.width - UiStyle.spaceMd
            padding: UiStyle.spaceMd
            leftPadding: UiStyle.spaceLg
            rightPadding: UiStyle.spaceLg
            hoverEnabled: true
            enabled: available
            highlighted: directory === page.backend.resultDirectory
            focusPolicy: Qt.NoFocus
            focus: ListView.isCurrentItem
            text: [title, statusLabel, metadata].filter(value => value.length > 0).join(" · ")
            Accessible.name: text
            Accessible.selectable: available
            Accessible.selected: highlighted

            Keys.onReturnPressed: historyItem.clicked()
            Keys.onEnterPressed: historyItem.clicked()
            onClicked: {
                historyList.currentIndex = index
                page.backend.viewResult(directory)
                page.openTranscript()
            }

            contentItem: ColumnLayout {
                spacing: UiStyle.spaceXs
                Label {
                    text: historyItem.title
                    font.pixelSize: UiStyle.titleMediumSize
                    font.variableAxes: ({ wght: UiStyle.titleMediumWeight })
                    color: historyItem.ink
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Label {
                    text: (historyItem.highlighted ? "✓ " : "") + historyItem.statusLabel
                    color: historyItem.ink
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Label {
                    text: historyItem.metadata
                    visible: text.length > 0
                    font.pixelSize: UiStyle.bodySmallSize
                    color: historyItem.highlighted ? historyItem.ink : UiStyle.colors.onSurfaceVariant
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }
            background: Rectangle {
                radius: UiStyle.radiusLg
                color: historyItem.highlighted ? UiStyle.colors.secondaryContainer : UiStyle.colors.surfaceContainer
                border.width: historyList.activeFocus && historyList.currentIndex === historyItem.index ? 2 : 0
                border.color: UiStyle.colors.primary
                Rectangle {
                    readonly property real stateOpacity: historyItem.down ? 0.12 : historyItem.hovered ? 0.08 : 0
                    property real animatedOpacity: stateOpacity
                    anchors.fill: parent
                    radius: UiStyle.radiusLg
                    color: historyItem.ink
                    opacity: UiStyle.reducedMotion ? stateOpacity : animatedOpacity
                    Behavior on animatedOpacity {
                        enabled: historyItem.visible && historyItem.enabled && !UiStyle.reducedMotion
                        NumberAnimation {
                            duration: historyItem.down ? UiStyle.pressDuration : UiStyle.hoverDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: UiStyle.fastEffects
                        }
                    }
                }
            }
        }
        Label {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, historyList.width - 2 * UiStyle.spaceLg)
            visible: historyList.count === 0 && page.backend.historyError.length === 0
            text: qsTr("Здесь появятся результаты из выбранных каталогов.")
            color: UiStyle.colors.onSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
    }
}
