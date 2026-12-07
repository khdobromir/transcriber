pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Transcribe

ApplicationWindow {
    id: gallery
    required property Backend backend
    width: 720; height: 540; visible: true
    color: UiStyle.colors.surface
    font.family: UiStyle.textFont.name
    Component.onCompleted: UiStyle.controller = backend.theme
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 24; spacing: 16
        RowLayout {
            UiButton {
                objectName: "probeButton"
                text: "Material 3"
                symbol: 0
                highlighted: true
                implicitHeight: UiStyle.primaryButtonHeight
            }
            UiButton { text: "Disabled"; enabled: false }
            UiCheck { objectName: "probeCheck"; text: "Checkbox"; checked: true }
        }
        UiField { objectName: "probeField"; text: "Selected text"; Layout.fillWidth: true }
        UiSwitch { objectName: "probeSwitch"; text: "Switch"; checked: true }
        UiCombo { model: ["First", "Second"] }
        UiSpin { from: 0; to: 256; value: 4 }
        UiTextArea { text: "Material surface"; Layout.fillWidth: true }
        UiChoiceGroup {
            id: demoChoices
            objectName: "probeChoices"
            choices: ["Small", "Medium", "Turbo"]
            currentIndex: 1
            Layout.fillWidth: true
            onActivated: function(index) { demoChoices.currentIndex = index }
        }
        UiProgress { objectName: "probeProgress"; Layout.fillWidth: true; value: 0.65 }
        Item { Layout.fillHeight: true }
    }
}
