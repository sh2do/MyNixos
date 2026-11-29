// The mango bar: 32 px at the top, inset 6 px, 10 px radius. Left: tags and
// the focused window's title. Centre: now playing. Right: tray, network,
// volume, battery, clock.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.bar

PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "forge-bar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: 6
        left: 6
        right: 6
    }
    implicitHeight: 32
    exclusiveZone: 32
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.barRadius
        color: Theme.panel
        border.width: 1
        border.color: Theme.outline

        RowLayout {
            id: left
            anchors.left: parent.left
            anchors.leftMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            // Stop before the centre piece.
            width: Math.min(implicitWidth, nowPlaying.x - 24 - anchors.leftMargin)

            Tags {
                output: bar.screen?.name ?? ""
            }
            Title {
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                output: bar.screen?.name ?? ""
            }
        }

        NowPlaying {
            id: nowPlaying
            anchors.centerIn: parent
            maxWidth: bar.width * 0.3
        }

        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            Tray {
                window: bar
            }
            Network {}
            Volume {}
            Battery {}
            Clock {}
        }
    }
}
