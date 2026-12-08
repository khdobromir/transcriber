pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Transcribe

ScrollView {
    id: page
    required property Backend backend
    clip: true
    rightPadding: UiStyle.spaceMd
    contentWidth: availableWidth

    FileDialog {
        id: imageDialog
        title: qsTr("Картинка для палитры")
        nameFilters: [qsTr("Изображения (*.png *.jpg *.jpeg *.webp *.gif *.bmp)")]
        onAccepted: {
            page.backend.theme.chooseImage(selectedFile)
            chooseImage.forceActiveFocus()
        }
        onRejected: chooseImage.forceActiveFocus()
    }

    ColumnLayout {
        width: page.availableWidth
        spacing: UiStyle.spaceLg
        UiCard {
            Layout.fillWidth: true
            ColumnLayout {
                anchors.fill: parent
                spacing: UiStyle.spaceLg
                Label {
                    text: qsTr("Ваши цвета")
                    font.pixelSize: UiStyle.titleLargeSize
                    font.variableAxes: ({ wght: UiStyle.titleLargeWeight })
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: width >= 580 ? 2 : 1
                    columnSpacing: UiStyle.spaceLg
                    rowSpacing: UiStyle.spaceLg
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: UiStyle.spaceMd
                        Label {
                            text: qsTr("Интерфейс подстраивается под ваш фон. Всё происходит локально.")
                            color: UiStyle.colors.onSurfaceVariant
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: UiStyle.spaceSm
                            UiButton {
                                text: qsTr("Текущие обои")
                                checked: page.backend.theme.source === "wallpaper"
                                Accessible.checkable: true
                                Accessible.checked: checked
                                onClicked: page.backend.theme.source = "wallpaper"
                            }
                            UiButton {
                                id: chooseImage
                                text: qsTr("Выбрать картинку…")
                                checked: page.backend.theme.source === "image"
                                Accessible.checkable: true
                                Accessible.checked: checked
                                onClicked: imageDialog.open()
                            }
                            UiButton {
                                text: qsTr("Повторить")
                                visible: page.backend.theme.source !== "color"
                                enabled: !page.backend.theme.analyzing
                                flat: true
                                onClicked: page.backend.theme.refresh()
                            }
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: UiStyle.spaceSm
                            Repeater {
                                model: ["#6750a4", "#0061a4", "#386a20", "#984061"]
                                delegate: UiButton {
                                    id: swatch
                                    required property string modelData
                                    width: UiStyle.fieldHeight
                                    height: UiStyle.fieldHeight
                                    checked: page.backend.theme.source === "color" && page.backend.theme.customColor.toString() === modelData
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: qsTr("Цвет %1").arg(modelData)
                                    Accessible.checkable: true
                                    Accessible.checked: checked
                                    background: Item {
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: swatch.visualFocus
                                            radius: width / 2
                                            color: "transparent"
                                            border.width: 2
                                            border.color: UiStyle.colors.primary
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: swatch.visualFocus ? UiStyle.spaceXs : 0
                                            radius: swatch.down ? UiStyle.radiusMd : width / 2
                                            color: swatch.modelData
                                            border.color: UiStyle.colors.outline
                                        }
                                    }
                                    contentItem: Text {
                                        text: swatch.checked ? "✓" : ""
                                        color: "white"
                                        font.pixelSize: UiStyle.titleLargeSize
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    ToolTip.visible: hovered
                                    ToolTip.text: modelData
                                    onClicked: page.backend.theme.customColor = modelData
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.maximumWidth: 420
                            spacing: UiStyle.spaceSm
                            UiField {
                                id: customColor
                                objectName: "customColorInput"
                                Layout.fillWidth: true
                                text: page.backend.theme.customColor.toString()
                                placeholderText: "#6750A4"
                                Accessible.name: qsTr("Собственный цвет HEX")
                                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                                onAccepted: if (acceptableInput) page.backend.theme.customColor = text
                            }
                            UiButton {
                                text: qsTr("Применить")
                                enabled: customColor.acceptableInput
                                onClicked: page.backend.theme.customColor = customColor.text
                            }
                        }
                        Label {
                            id: paletteStatus
                            text: page.backend.theme.status
                            color: UiStyle.colors.onSurfaceVariant
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }
                        UiProgress {
                            Layout.fillWidth: true
                            visible: page.backend.theme.analyzing
                            indeterminate: true
                            Accessible.name: paletteStatus.text
                        }
                    }
                    UiCard {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 240
                        Layout.maximumWidth: 270
                        Layout.alignment: Qt.AlignTop
                        fillColor: UiStyle.colors.surface
                        cornerRadius: UiStyle.radiusMd
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: UiStyle.spaceSm
                            Label {
                                text: qsTr("Предпросмотр")
                                font.pixelSize: UiStyle.titleMediumSize
                                font.variableAxes: ({ wght: UiStyle.titleMediumWeight })
                            }
                            Label {
                                text: qsTr("Текст расшифровки")
                                color: UiStyle.colors.onSurface
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: UiStyle.spaceSm
                                Rectangle {
                                    implicitWidth: actionSample.implicitWidth + 2 * UiStyle.spaceMd
                                    implicitHeight: UiStyle.buttonHeight
                                    radius: height / 2
                                    color: UiStyle.colors.primary
                                    Label {
                                        id: actionSample
                                        anchors.centerIn: parent
                                        text: qsTr("Начать")
                                        color: UiStyle.colors.onPrimary
                                        font.variableAxes: ({ wght: UiStyle.labelLargeWeight })
                                    }
                                }
                                Rectangle {
                                    implicitWidth: selectedSample.implicitWidth + 2 * UiStyle.spaceMd
                                    implicitHeight: UiStyle.buttonHeight
                                    radius: UiStyle.radiusMd
                                    color: UiStyle.colors.secondaryContainer
                                    Label {
                                        id: selectedSample
                                        anchors.centerIn: parent
                                        text: qsTr("✓ Выбрано")
                                        color: UiStyle.colors.onSecondaryContainer
                                    }
                                }
                            }
                            UiStatus {
                                text: qsTr("Готово")
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
        UiCard {
            Layout.fillWidth: true
            ColumnLayout {
                anchors.fill: parent
                spacing: UiStyle.spaceMd
                Label {
                    text: qsTr("Оформление и язык")
                    font.pixelSize: UiStyle.titleLargeSize
                    font.variableAxes: ({ wght: UiStyle.titleLargeWeight })
                }
                Label { text: qsTr("Режим темы") }
                UiChoiceGroup {
                    id: modePicker
                    objectName: "themeModePicker"
                    readonly property list<string> modes: ["system", "light", "dark"]
                    choices: [qsTr("Системный"), qsTr("Светлый"), qsTr("Тёмный")]
                    currentIndex: Math.max(0, modes.indexOf(page.backend.theme.mode))
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    Accessible.name: qsTr("Режим темы")
                    onActivated: function(index) { page.backend.theme.mode = modes[index] }
                }
                Label { text: qsTr("Цветовая схема") }
                UiCombo {
                    objectName: "themeSchemePicker"
                    textRole: "label"
                    valueRole: "id"
                    model: [
                        { id: "tonal-spot", label: qsTr("Тональная") },
                        { id: "expressive", label: qsTr("Выразительная") },
                        { id: "vibrant", label: qsTr("Яркая") },
                        { id: "neutral", label: qsTr("Нейтральная") }
                    ]
                    currentIndex: model.findIndex(option => option.id === page.backend.theme.scheme)
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    Accessible.name: qsTr("Цветовая схема")
                    onActivated: page.backend.theme.scheme = currentValue
                }
                UiSwitch {
                    objectName: "reducedMotionSwitch"
                    Layout.fillWidth: true
                    text: qsTr("Уменьшить анимации")
                    checked: page.backend.theme.reducedMotion
                    onToggled: page.backend.theme.reducedMotion = checked
                }
                Label { text: qsTr("Язык интерфейса") }
                UiCombo {
                    objectName: "languagePicker"
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    model: ["Автоматически / Automatic", "Русский", "English"]
                    currentIndex: page.backend.language ? Math.max(0, ["auto", "ru", "en"].indexOf(page.backend.language.selection)) : 0
                    Accessible.name: qsTr("Язык интерфейса")
                    onActivated: if (page.backend.language) page.backend.language.selection = ["auto", "ru", "en"][currentIndex]
                }
            }
        }
    }
}
