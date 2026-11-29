// A glyph you can click; a faint fill while hovered.
import QtQuick
import qs

Rectangle {
    id: button

    property alias glyph: icon.text
    property int size: 16
    property bool muted: false
    property bool enabledAction: true
    signal clicked()

    implicitWidth: size + 14
    implicitHeight: size + 10
    radius: 8
    color: area.containsMouse && enabledAction ? Theme.containerHigh : "transparent"
    opacity: enabledAction ? 1 : 0.4

    Glyph {
        id: icon
        anchors.centerIn: parent
        size: button.size
        muted: button.muted
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: button.enabledAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (button.enabledAction) button.clicked()
    }
}
