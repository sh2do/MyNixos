// A desktop card: the panel fill, a 1 px outline, a small lowercase label
// top-left and whatever the card puts in `content`. Shown and hidden with a
// short fade; while hidden it takes no space in the column.
import QtQuick
import QtQuick.Layouts
import qs

Rectangle {
    id: card

    property string label: ""
    // Text at the label's right, e.g. the player's name.
    property string note: ""
    property bool shown: true
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 2 * Theme.pad
    radius: Theme.cardRadius
    color: Theme.panel
    border.width: 1
    border.color: Theme.outline

    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic }
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Theme.pad
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            visible: card.label !== "" || card.note !== ""
            Txt {
                text: card.label
                small: true
                muted: true
            }
            Item { Layout.fillWidth: true }
            Txt {
                text: card.note
                small: true
                muted: true
                elide: Text.ElideLeft
                Layout.maximumWidth: card.width / 2
            }
        }

        Item {
            id: body
            Layout.fillWidth: true
            implicitHeight: childrenRect.height
        }
    }
}
