// Status notifier items. Left click activates (or opens the menu when that's
// all the item has), right click opens its menu, scroll is passed through.
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs

Row {
    id: tray

    required property var window
    spacing: 8
    visible: SystemTray.items.values.length > 0

    Repeater {
        model: SystemTray.items

        MouseArea {
            id: slot
            required property SystemTrayItem modelData
            width: 16
            height: 16
            anchors.verticalCenter: parent?.verticalCenter
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor

            function menu() {
                const p = tray.window.mapFromItem(slot, 0, slot.height + 8);
                modelData.display(tray.window, p.x, p.y);
            }

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && modelData.onlyMenu)) {
                    if (modelData.hasMenu)
                        menu();
                } else if (mouse.button === Qt.MiddleButton) {
                    modelData.secondaryActivate();
                } else {
                    modelData.activate();
                }
            }
            onWheel: wheel => modelData.scroll(wheel.angleDelta.y / 120, false)

            IconImage {
                anchors.fill: parent
                source: slot.modelData.icon
                asynchronous: true
            }
        }
    }
}
