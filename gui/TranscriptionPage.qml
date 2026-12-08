pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Transcribe

ScrollView {
    id: page
    required property Backend backend
    readonly property var recognitionLanguages: [{code: "auto", name: qsTr("Автоопределение"), otherName: ""}].concat(
        backend.recognitionLanguages(backend.language ? backend.language.effectiveLanguage : "ru"))
    readonly property int formMinimumWidth: 400
    readonly property int readerMinimumWidth: 420
    readonly property bool twoPane: availableWidth >= formMinimumWidth + UiStyle.spaceXl + readerMinimumWidth
    clip: true
    rightPadding: UiStyle.spaceMd // Space for the overlay scrollbar at either breakpoint.
    contentWidth: availableWidth
    contentHeight: workspace.height
    function chooseSource(): void { inputDialog.open() }
    function revealSelectedResult(): void {
        if (!visible) return
        const viewport = contentItem as Flickable
        if (!twoPane && viewport)
            viewport.contentY = Math.min(resultPanel.y, Math.max(0, viewport.contentHeight - viewport.height))
        transcript.focusEditor()
    }
    function runTask(): void {
        if (backend.active || recognitionDialog.opened || source.text.trim().length === 0) return
        backend.start(source.text.trim(), {
            model: customModel.text.trim() || modelPicker.currentText,
            language: backend.draft.recognitionLanguage,
            output: outputPath.text.trim(),
            threads: threadCount.value, chunks: chunkCount.value, jobs: jobCount.value,
            vad: vad.checked, prompt: prompt.text, cookies: cookies.text.trim(), browser: browser.text.trim(),
            cache: cache.checked, refreshCache: refreshCache.checked, cacheDirectory: cachePath.text.trim(),
            cacheLimit: cacheLimit.value, keepAudio: keepAudio.checked
        })
    }
    FileDialog {
        id: inputDialog
        title: qsTr("Выберите видео или аудиофайл")
        fileMode: FileDialog.OpenFile
        onAccepted: { page.backend.setDraftValue("source", page.backend.filePath(selectedFile)); source.forceActiveFocus() }
        onRejected: source.forceActiveFocus()
    }
    FolderDialog {
        id: outputDialog
        title: qsTr("Каталог результатов")
        onAccepted: { outputPath.text = page.backend.filePath(selectedFolder); outputPath.forceActiveFocus() }
        onRejected: outputPath.forceActiveFocus()
    }
    Dialog {
        id: recognitionDialog
        objectName: "recognitionLanguageDialog"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 32)
        height: Math.min(480, parent.height - 32)
        modal: true
        title: qsTr("Язык распознавания")
        enter: Transition {}
        exit: Transition {}
        background: Rectangle { radius: UiStyle.radiusXl; color: UiStyle.colors.surfaceContainerHigh }
        onOpened: {
            languageSearch.clear()
            languageSearch.forceActiveFocus()
        }
        onClosed: recognitionPicker.forceActiveFocus()

        function choose(index: int): void {
            if (index < 0 || index >= languageResults.count) return
            page.backend.setRecognitionLanguage(languageResults.model[index].code)
            close()
        }

        contentItem: ColumnLayout {
            spacing: 8
            UiField {
                id: languageSearch
                objectName: "recognitionLanguageSearch"
                Layout.fillWidth: true
                placeholderText: qsTr("Поиск по названию или коду")
                onAccepted: recognitionDialog.choose(languageResults.currentIndex)
                Accessible.name: placeholderText
                Keys.onDownPressed: if (languageResults.count > 0) languageResults.forceActiveFocus()
            }
            ListView {
                id: languageResults
                objectName: "recognitionLanguageResults"
                Layout.fillWidth: true
                Layout.fillHeight: true
                keyNavigationEnabled: true
                clip: true
                model: {
                    const query = languageSearch.text.trim().toLowerCase()
                    const exact = page.recognitionLanguages.find(language => language.code === query)
                    const matches = page.recognitionLanguages.filter(language => language !== exact
                        && (language.code.includes(query) || language.name.toLowerCase().includes(query)
                            || language.otherName.toLowerCase().includes(query)))
                    return exact ? [exact].concat(matches) : matches
                }
                onModelChanged: currentIndex = count > 0 ? 0 : -1
                Keys.onReturnPressed: recognitionDialog.choose(currentIndex)
                Keys.onEnterPressed: recognitionDialog.choose(currentIndex)
                ScrollBar.vertical: ScrollBar {}
                delegate: UiButton {
                    required property int index
                    required property var modelData
                    width: languageResults.width
                    text: modelData.code === "auto" ? modelData.name : modelData.name + " (" + modelData.code + ")"
                    checked: modelData.code === page.backend.draft.recognitionLanguage
                    highlighted: ListView.isCurrentItem
                    onClicked: recognitionDialog.choose(index)
                }
                Label {
                    parent: languageResults
                    anchors.centerIn: languageResults
                    visible: languageResults.count === 0
                    text: qsTr("Языки не найдены")
                }
            }
        }
    }
    GridLayout {
        id: workspace
        width: page.availableWidth
        height: page.twoPane ? Math.max(implicitHeight, page.availableHeight) : implicitHeight
        columns: page.twoPane ? 2 : 1
        columnSpacing: UiStyle.spaceXl
        rowSpacing: UiStyle.spaceLg

        ColumnLayout {
            spacing: UiStyle.spaceLg
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Layout.minimumWidth: page.twoPane ? page.formMinimumWidth : 0
            Layout.preferredWidth: page.formMinimumWidth
            Layout.maximumWidth: page.twoPane ? 480 : Number.POSITIVE_INFINITY

            UiCard {
                padding: UiStyle.spaceXl
                cornerRadius: UiStyle.radiusXl
                fillColor: UiStyle.colors.primaryContainer
                Layout.fillWidth: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: UiStyle.spaceMd
                    Label {
                        text: qsTr("Видео, аудио или ссылка")
                        color: UiStyle.colors.onPrimaryContainer
                        font.pixelSize: UiStyle.titleLargeSize
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    GridLayout {
                        columns: width >= 420 ? 2 : 1
                        columnSpacing: UiStyle.spaceMd
                        rowSpacing: UiStyle.spaceSm
                        Layout.fillWidth: true
                        UiField {
                            id: source
                            objectName: "sourceInput"
                            text: page.backend.draft.source
                            placeholderText: qsTr("Вставьте URL или выберите файл")
                            enabled: !page.backend.active
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Файл или URL")
                            onTextChanged: page.backend.setDraftValue("source", text)
                            onAccepted: page.runTask()
                        }
                        UiButton { text: qsTr("Выбрать файл…"); enabled: !page.backend.active; onClicked: inputDialog.open() }
                    }
                }
            }

            UiCard {
                Layout.fillWidth: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: UiStyle.spaceSm
                    RowLayout {
                        spacing: UiStyle.spaceMd
                        Layout.fillWidth: true
                        Label { text: qsTr("Модель"); Layout.fillWidth: true }
                        UiChoiceGroup {
                            id: modelPicker
                            objectName: "modelPicker"
                            choices: ["small", "medium", "turbo"]
                            currentIndex: Math.max(0, choices.indexOf(page.backend.draft.model))
                            enabled: !page.backend.active
                            Layout.fillWidth: true
                            Layout.maximumWidth: 300
                            Accessible.name: qsTr("Модель распознавания")
                            onActivated: function(index) { page.backend.setDraftValue("model", choices[index]) }
                        }
                    }
                    Label { text: qsTr("Язык распознавания") }
                    UiButton {
                        id: recognitionPicker
                        objectName: "recognitionLanguagePicker"
                        enabled: !page.backend.active
                        text: page.recognitionLanguages.find(language => language.code === page.backend.draft.recognitionLanguage)?.name ?? ""
                        Layout.fillWidth: true
                        Accessible.name: qsTr("Язык распознавания: %1").arg(text)
                        onClicked: recognitionDialog.open()
                    }
                    Label { text: qsTr("Результаты") }
                    RowLayout {
                        spacing: UiStyle.spaceMd
                        Layout.fillWidth: true
                        UiField { id: outputPath; text: page.backend.draft.output; onTextChanged: page.backend.setDraftValue("output", text); Layout.fillWidth: true; enabled: !page.backend.active; Accessible.name: qsTr("Каталог результатов") }
                        UiButton { text: "…"; enabled: !page.backend.active; Accessible.name: qsTr("Выбрать каталог результатов"); onClicked: outputDialog.open() }
                    }
                    UiCheck {
                        id: advanced
                        text: qsTr("Расширенные настройки")
                        onToggled: {
                            if (checked && !UiStyle.reducedMotion) revealAdvanced.restart()
                            else revealAdvanced.complete()
                        }
                    }
                    GridLayout {
                        visible: advanced.checked
                        columns: 1
                        enabled: !page.backend.active
                        Layout.fillWidth: true
                        transform: Translate { id: advancedOffset }
                        onVisibleChanged: if (!visible) revealAdvanced.complete()
                        NumberAnimation {
                            id: revealAdvanced
                            target: advancedOffset
                            property: "y"
                            from: -UiStyle.spaceXs
                            to: 0
                            duration: UiStyle.selectionDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: UiStyle.fastSpatial
                        }
                        Connections {
                            target: UiStyle
                            function onReducedMotionChanged(): void {
                                if (UiStyle.reducedMotion) revealAdvanced.complete()
                            }
                        }
                        Label { text: qsTr("Потоки / части / работники") }
                        RowLayout {
                            UiSpin { id: threadCount; onValueModified: page.backend.setDraftValue("threads", value); from: 0; to: 256; value: page.backend.draft.threads; editable: true; Accessible.name: qsTr("Потоки; ноль означает автоматически") }
                            UiSpin { id: chunkCount; onValueModified: page.backend.setDraftValue("chunks", value); from: 1; to: 256; value: page.backend.draft.chunks; editable: true; Accessible.name: qsTr("Число частей") }
                            UiSpin { id: jobCount; onValueModified: page.backend.setDraftValue("jobs", value); from: 0; to: chunkCount.value; value: page.backend.draft.jobs; editable: true; Accessible.name: qsTr("Работники; ноль означает автоматически") }
                        }
                        Label { text: qsTr("0 — автоматически; одна часть по умолчанию"); opacity: 0.65; Layout.columnSpan: 1 }
                        Label { text: qsTr("Термины лекции") }
                        UiField { id: prompt; text: page.backend.draft.prompt || ""; onTextChanged: page.backend.setDraftValue("prompt", text); Layout.fillWidth: true; Accessible.name: qsTr("Подсказка с терминами") }
                        Label { text: qsTr("Другая модель (.bin)") }
                        UiField { id: customModel; text: page.backend.draft.customModel || ""; onTextChanged: page.backend.setDraftValue("customModel", text); Layout.fillWidth: true; placeholderText: qsTr("Необязательно: полный путь"); Accessible.name: qsTr("Путь к собственной модели") }
                        Label { text: qsTr("Файл cookies") }
                        UiField { id: cookies; text: page.backend.draft.cookies || ""; onTextChanged: page.backend.setDraftValue("cookies", text); Layout.fillWidth: true; placeholderText: qsTr("Файл Netscape; не сохраняется в настройках"); Accessible.name: qsTr("Путь к файлу cookies") }
                        Label { text: qsTr("Cookies из браузера") }
                        UiField { id: browser; text: page.backend.draft.browser || ""; onTextChanged: page.backend.setDraftValue("browser", text); Layout.fillWidth: true; placeholderText: "firefox / chromium:profile"; Accessible.name: qsTr("Браузер и профиль для cookies") }
                        Label { text: qsTr("Каталог кэша") }
                        UiField { id: cachePath; text: page.backend.draft.cacheDirectory || ""; onTextChanged: page.backend.setDraftValue("cacheDirectory", text); Layout.fillWidth: true; placeholderText: qsTr("По умолчанию"); Accessible.name: qsTr("Каталог медиакэша") }
                        Label { text: qsTr("Лимит кэша, ГиБ") }
                        UiSpin { id: cacheLimit; onValueModified: page.backend.setDraftValue("cacheLimit", value); from: 1; to: 1048576; value: page.backend.draft.cacheLimit; editable: true; Accessible.name: qsTr("Лимит кэша в ГиБ") }
                        Flow { Layout.fillWidth: true; spacing: UiStyle.spaceSm; UiCheck { id: vad; onToggled: page.backend.setDraftValue("vad", checked); text: qsTr("Определять речь (VAD)"); checked: page.backend.draft.vad } UiCheck { id: keepAudio; checked: page.backend.draft.keepAudio; onToggled: page.backend.setDraftValue("keepAudio", checked); text: qsTr("Сохранить рабочее аудио") } }
                        Flow { Layout.fillWidth: true; spacing: UiStyle.spaceSm; UiCheck { id: cache; onToggled: page.backend.setDraftValue("cache", checked); text: qsTr("Использовать кэш"); checked: page.backend.draft.cache } UiCheck { id: refreshCache; checked: page.backend.draft.refreshCache && cache.checked; onToggled: page.backend.setDraftValue("refreshCache", checked); text: qsTr("Скачать заново"); enabled: cache.checked; onEnabledChanged: if (!enabled) page.backend.setDraftValue("refreshCache", false) } }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: UiStyle.spaceSm
                        UiButton {
                            text: qsTr("Начать расшифровку")
                            highlighted: true
                            implicitHeight: UiStyle.primaryButtonHeight
                            enabled: !page.backend.active && source.text.trim().length > 0
                            onClicked: page.runTask()
                        }
                        UiButton { text: qsTr("Отменить"); visible: page.backend.busy; enabled: page.backend.canCancel; onClicked: page.backend.cancel() }
                    }
                }
            }

            UiCard {
                Layout.fillWidth: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: UiStyle.spaceSm
                    UiStatus { text: qsTr("Текущая задача · %1").arg(page.backend.status); failure: page.backend.error.length > 0; active: page.backend.busy; Layout.fillWidth: true }
                    Label { text: page.backend.stage; visible: page.backend.busy; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    ScrollView {
                        visible: page.backend.error.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(120, taskMessage.implicitHeight)
                        UiTextArea { id: taskMessage; objectName: "taskError"; text: page.backend.error; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; Accessible.name: qsTr("Ошибка текущей задачи") }
                    }
                    Label { text: qsTr("Предупреждение задачи: %1").arg(page.backend.warning); visible: page.backend.warning.length > 0; wrapMode: Text.WordWrap; Layout.fillWidth: true; textFormat: Text.PlainText }
                    Label { objectName: "taskOpenError"; text: page.backend.taskOpenError; visible: text.length > 0; wrapMode: Text.WordWrap; Layout.fillWidth: true; textFormat: Text.PlainText }
                    UiProgress { animated: false; Layout.fillWidth: true; indeterminate: page.backend.progress < 0; value: page.backend.progress; visible: page.backend.busy; Accessible.name: qsTr("Прогресс распознавания") }
                    Label { text: page.backend.eta; visible: text.length > 0 && page.backend.busy }
                    Flow {
                        visible: page.backend.canRetry || page.backend.taskResultDirectory.length > 0
                        Layout.fillWidth: true; spacing: UiStyle.spaceSm
                        UiButton { objectName: "retryTask"; text: qsTr("Повторить задачу"); visible: page.backend.canRetry; onClicked: page.backend.retry() }
                        UiButton { text: qsTr("Каталог задачи"); visible: page.backend.taskResultDirectory.length > 0; onClicked: page.backend.openTaskResult() }
                        UiButton { text: qsTr("Журналы задачи"); visible: page.backend.taskResultDirectory.length > 0; onClicked: page.backend.openTaskResult("logs") }
                    }
                }
            }
        }

        UiCard {
            id: resultPanel
            padding: UiStyle.spaceXl
            cornerRadius: UiStyle.radiusXl
            fillColor: UiStyle.colors.surfaceContainerLow
            Layout.fillWidth: true
            Layout.fillHeight: page.twoPane
            Layout.alignment: Qt.AlignTop
            Layout.minimumWidth: page.twoPane ? page.readerMinimumWidth : 0
            Layout.preferredWidth: page.readerMinimumWidth
            Layout.maximumHeight: page.twoPane ? Math.max(implicitHeight, page.availableHeight) : Number.POSITIVE_INFINITY

            ColumnLayout {
                anchors.fill: parent
                spacing: UiStyle.spaceLg
                Label {
                    text: qsTr("Текст расшифровки")
                    font.pixelSize: UiStyle.titleLargeSize
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                ColumnLayout {
                    visible: page.backend.resultDirectory.length > 0
                    spacing: UiStyle.spaceSm
                    Layout.fillWidth: true
                    Label { objectName: "selectedResultStatus"; text: qsTr("Выбранный результат · %1").arg(page.backend.selectedStatus); font.weight: Font.DemiBold; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Label { text: page.backend.resultDirectory; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; Layout.fillWidth: true; color: UiStyle.colors.onSurfaceVariant }
                    UiButton { text: qsTr("Показать результат текущей задачи"); visible: page.backend.taskResultDirectory.length > 0 && page.backend.resultDirectory !== page.backend.taskResultDirectory; onClicked: page.backend.viewCurrentResult() }
                    Flow {
                        spacing: UiStyle.spaceSm
                        Layout.fillWidth: true
                        UiButton { text: qsTr("Каталог"); onClicked: page.backend.openResult() }
                        UiButton { text: qsTr("Полный TXT"); onClicked: page.backend.openResult("txt") }
                        UiButton { text: "SRT"; onClicked: page.backend.openResult("srt") }
                        UiButton { text: "VTT"; onClicked: page.backend.openResult("vtt") }
                        UiButton { text: qsTr("Журналы"); onClicked: page.backend.openResult("logs") }
                        UiButton {
                            objectName: "restoreHistoryInput"
                            visible: page.backend.canRestoreHistoryInput
                            text: qsTr("Повторить расшифровку…")
                            onClicked: {
                                page.backend.restoreHistoryInput()
                                page.ScrollBar.vertical.position = 0
                                source.forceActiveFocus()
                            }
                        }
                    }
                    Label { text: page.backend.previewError; visible: text.length > 0; textFormat: Text.PlainText; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Label { objectName: "resultOpenError"; text: page.backend.resultOpenError; visible: text.length > 0; textFormat: Text.PlainText; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                }
                TranscriptView {
                    id: transcript
                    backend: page.backend
                    Layout.fillWidth: true
                    Layout.fillHeight: page.twoPane
                }
            }
        }
    }
}
