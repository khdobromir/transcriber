pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Transcribe

RowLayout {
    id: group
    required property list<string> choices
    required property int currentIndex
    readonly property string currentText: choices[currentIndex] ?? ""
    signal activated(index: int)

    spacing: UiStyle.connectedGap
    uniformCellSizes: true
    Accessible.role: Accessible.Grouping

    function moveTo(index: int): void {
        const next = (index + choices.length) % choices.length
        activated(next)
        buttons.itemAt(next)?.forceActiveFocus(Qt.TabFocusReason)
    }

    Repeater {
        id: buttons
        model: group.choices.length
        delegate: UiButton {
            id: option
            required property int index
            readonly property bool mirroredGroup: group.LayoutMirroring.enabled
            text: group.choices[index]
            checkable: true
            autoExclusive: true
            checked: group.currentIndex === index
            focusPolicy: checked || activeFocus ? Qt.StrongFocus : Qt.ClickFocus
            joinLeft: mirroredGroup ? index < buttons.count - 1 : index > 0
            joinRight: mirroredGroup ? index > 0 : index < buttons.count - 1
            Layout.fillWidth: true
            Layout.minimumWidth: implicitWidth
            Accessible.role: Accessible.RadioButton
            onClicked: group.activated(index)
            Keys.onLeftPressed: group.moveTo(index + (mirroredGroup ? 1 : -1))
            Keys.onRightPressed: group.moveTo(index + (mirroredGroup ? -1 : 1))
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Home) group.moveTo(0)
                else if (event.key === Qt.Key_End) group.moveTo(buttons.count - 1)
                else return
                event.accepted = true
            }
        }
    }
}
