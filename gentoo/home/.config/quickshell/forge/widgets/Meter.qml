// A thin horizontal bar: `value` 0..1 filled in on_surface (ember when
// `hot`), the rest outline_variant. Click or drag to `pick` a value when
// `interactive`.
import QtQuick
import qs

Item {
    id: meter

    property real value: 0
    property bool hot: false
    property color fill: hot ? Theme.ember : Theme.text
    property int thickness: 3
    property bool interactive: false
    signal pick(real frac)

    implicitHeight: interactive ? 12 : thickness

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: meter.thickness
        radius: height / 2
        color: Theme.outline

        Rectangle {
            width: Math.max(0, Math.min(1, meter.value)) * parent.width
            height: parent.height
            radius: parent.radius
            color: meter.fill
            Behavior on width {
                NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: meter.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => meter.pick(mouse.x / width)
    }
}
