pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Transcribe

ScrollView {
    id: page
    required property Backend backend
    clip: true
    rightPadding: UiStyle.spaceMd
    contentWidth: availableWidth

    FileDialog {
        id: modelDialog
        property bool vadModel: false
        title: qsTr("Импорт модели из файла")
        nameFilters: [qsTr("Модель GGML (*.bin)")]
        onAccepted: {
            page.backend.importModel(page.backend.filePath(selectedFile), vadModel ? "vad" : page.backend.draft.model)
            modelMessage.forceActiveFocus()
        }
        onRejected: (vadModel ? vadImport : modelImport).forceActiveFocus()
    }

    ColumnLayout {
        width: page.availableWidth
        spacing: UiStyle.spaceLg
        Label {
            text: qsTr("Скорость и качество зависят от записи и компьютера.")
            color: UiStyle.colors.onSurfaceVariant
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        Repeater {
            model: [
                { name: "small", description: qsTr("Быстрее и легче") },
                { name: "medium", description: qsTr("Модель по умолчанию") },
                { name: "turbo", description: qsTr("Альтернативная модель") }
            ]
            delegate: UiCard {
                id: modelCard
                required property var modelData
                readonly property bool selected: page.backend.draft.model === modelData.name
                readonly property color ink: selected ? UiStyle.colors.onSecondaryContainer : UiStyle.colors.onSurface
                fillColor: selected ? UiStyle.colors.secondaryContainer : UiStyle.colors.surfaceContainer
                Layout.fillWidth: true

                RowLayout {
                    anchors.fill: parent
                    spacing: UiStyle.spaceMd
                    ColumnLayout {
                        spacing: UiStyle.spaceXs
                        Layout.fillWidth: true
                        Label {
                            text: modelCard.modelData.name
                            font.pixelSize: UiStyle.titleLargeSize
                            font.variableAxes: ({ wght: UiStyle.titleLargeWeight })
                            color: modelCard.ink
                        }
                        Label {
                            text: modelCard.modelData.description
                            color: modelCard.selected ? modelCard.ink : UiStyle.colors.onSurfaceVariant
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                    UiButton {
                        text: modelCard.selected ? qsTr("Выбрана") : qsTr("Выбрать")
                        checked: modelCard.selected
                        enabled: !page.backend.active
                        Accessible.name: modelCard.modelData.name + " · " + text
                        Accessible.checkable: true
                        Accessible.checked: checked
                        onClicked: page.backend.setDraftValue("model", modelCard.modelData.name)
                    }
                }
            }
        }
        UiCard {
            Layout.fillWidth: true
            ColumnLayout {
                anchors.fill: parent
                spacing: UiStyle.spaceMd
                Flow {
                    Layout.fillWidth: true
                    spacing: UiStyle.spaceSm
                    UiButton {
                        text: qsTr("Скачать %1 и VAD").arg(page.backend.draft.model)
                        highlighted: true
                        enabled: !page.backend.active
                        onClicked: page.backend.downloadModel(page.backend.draft.model)
                    }
                    UiButton {
                        id: modelImport
                        text: qsTr("Импорт %1…").arg(page.backend.draft.model)
                        enabled: !page.backend.active
                        onClicked: { modelDialog.vadModel = false; modelDialog.open() }
                    }
                    UiButton {
                        id: vadImport
                        text: qsTr("Импорт VAD…")
                        enabled: !page.backend.active
                        onClicked: { modelDialog.vadModel = true; modelDialog.open() }
                    }
                }
                ScrollView {
                    visible: modelMessage.text.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(160, modelMessage.implicitHeight)
                    UiTextArea {
                        id: modelMessage
                        text: page.backend.modelStatus
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        Accessible.name: qsTr("Состояние установки модели")
                    }
                }
                UiProgress {
                    animated: false
                    visible: page.backend.modelBusy
                    Layout.fillWidth: true
                    indeterminate: page.backend.modelProgress < 0
                    value: Math.max(0, page.backend.modelProgress)
                    Accessible.name: modelMessage.text
                }
                UiButton {
                    text: qsTr("Сохранить резервную копию и восстановить")
                    visible: page.backend.modelCanRecover
                    enabled: !page.backend.active
                    onClicked: page.backend.recoverModel()
                }
                Label {
                    text: qsTr("Резервная копия: %1").arg(page.backend.modelBackupPath)
                    visible: page.backend.modelBackupPath.length > 0
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Label {
                    text: qsTr("Каталог данных: %1").arg(page.backend.appHome)
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: UiStyle.colors.onSurfaceVariant
                }
                Label {
                    text: qsTr("Перед использованием файл проверяется по SHA-256. Для работы с локальными записями после установки моделей интернет не нужен.")
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }
    }
}
