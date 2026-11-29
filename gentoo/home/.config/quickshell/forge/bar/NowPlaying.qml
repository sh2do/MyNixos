// "title · artist" with a 2 px ember progress line under it; hidden when
// nothing plays. Click: play/pause. Scroll: next / previous.
import QtQuick
import qs
import qs.widgets
import "../lib/fmt.js" as Fmt

Item {
    id: np

    property real maxWidth: 400
    readonly property bool shown: Media.isPlaying

    implicitWidth: Math.min(label.implicitWidth, maxWidth)
    implicitHeight: 32
    width: implicitWidth
    height: implicitHeight
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic }
    }

    Txt {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -1
        width: np.width
        text: Fmt.nowPlaying(Media.title, Media.artist)
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: label.bottom
        anchors.topMargin: 3
        height: 2
        radius: 1
        color: Theme.outline

        Rectangle {
            height: parent.height
            radius: 1
            width: parent.width * Fmt.progress(Media.player?.position ?? 0, Media.player?.length ?? 0)
            color: Theme.ember
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Media.toggle()
        onWheel: wheel => wheel.angleDelta.y < 0 ? Media.next() : Media.previous()
    }
}
