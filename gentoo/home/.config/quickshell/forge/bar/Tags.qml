// mango's tags on one output as small pills: the active one filled in ember,
// occupied ones in on_surface, empty ones in outline_variant. Click to view.
import QtQuick
import qs
import qs.widgets

Row {
    id: tags

    property string output: ""
    spacing: 3

    Repeater {
        model: Mango.tagsOn(tags.output)

        Rectangle {
            required property var modelData
            readonly property bool active: modelData.active
            width: 22
            height: 20
            radius: 6
            color: active ? Theme.ember : area.containsMouse ? Theme.containerHigh : "transparent"
            Behavior on color {
                ColorAnimation { duration: Theme.anim; easing.type: Easing.OutCubic }
            }

            Txt {
                anchors.centerIn: parent
                text: modelData.index
                small: true
                font.weight: parent.active || modelData.occupied ? Font.DemiBold : Font.Normal
                color: parent.active ? Theme.surface
                    : modelData.urgent ? Theme.ember
                    : modelData.occupied ? Theme.text : Theme.outline
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Mango.view(modelData.index)
            }
        }
    }
}
