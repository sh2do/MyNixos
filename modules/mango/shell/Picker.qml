// The wallpaper picker: a frosted plum card of thumbnails over a dimmed
// screen. Toggle it with `qs -c mango ipc call picker toggle` (Mod+Ctrl+W).
// Arrows or hjkl move, Enter or a click picks, Esc or a click outside closes.
// The lichen ring is the cursor; a rose dot marks the one on screen now.
// Picking runs `mango-wall set ID`; Background follows the state file.
// Only loaded while open, so the thumbnails cost nothing the rest of the time.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "." as M

Scope {
    id: root

    // Background, for the wall directory, the id -> file map and the current id.
    required property var background

    property bool open: false
    property var ids: []

    function toggle() {
        if (open) {
            open = false;
        } else {
            list.running = true;
            open = true;
        }
    }

    IpcHandler {
        target: "picker"
        function toggle(): void {
            root.toggle();
        }
    }

    // One id per line; only those walls.json knows a file for.
    Process {
        id: list
        command: ["mango-wall", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n"), out = [];
                for (let i = 0; i < lines.length; i++)
                    if (lines[i].length && root.background.walls[lines[i]])
                        out.push(lines[i]);
                root.ids = out;
            }
        }
    }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: win

            screen: root.background.screen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "mango-picker"
            color: "transparent"

            function choose(id) {
                Quickshell.execDetached(["mango-wall", "set", id]);
                root.open = false;
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(M.Palette.bg, 0.55)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.open = false
                }
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: grid.width + 40
                height: grid.height + title.height + 56
                radius: M.Palette.radius + 4
                color: Qt.alpha(M.Palette.surface, 0.94)
                border.width: 1
                border.color: M.Palette.line
                opacity: 0
                scale: 0.97

                Component.onCompleted: enter.start()

                ParallelAnimation {
                    id: enter
                    NumberAnimation { target: card; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { target: card; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
                }

                // Swallow clicks so they don't reach the dim layer.
                MouseArea {
                    anchors.fill: parent
                }

                Text {
                    id: title
                    x: 24
                    y: 18
                    text: "wallpaper"
                    color: M.Palette.muted
                    font.family: M.Palette.font
                    font.pixelSize: M.Palette.fontSize + 1
                    font.letterSpacing: 2
                }

                GridView {
                    id: grid

                    readonly property int columns: Math.min(4, Math.max(1, count))

                    x: 20
                    anchors.top: title.bottom
                    anchors.topMargin: 12
                    width: columns * cellWidth
                    height: Math.ceil(count / columns) * cellHeight
                    cellWidth: 256
                    cellHeight: 160
                    interactive: false
                    focus: true
                    model: root.ids
                    currentIndex: Math.max(0, root.ids.indexOf(root.background.wallId))

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape)
                            root.open = false;
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                            win.choose(root.ids[currentIndex]);
                        else if (event.key === Qt.Key_L || event.key === Qt.Key_Right)
                            moveCurrentIndexRight();
                        else if (event.key === Qt.Key_H || event.key === Qt.Key_Left)
                            moveCurrentIndexLeft();
                        else if (event.key === Qt.Key_J || event.key === Qt.Key_Down)
                            moveCurrentIndexDown();
                        else if (event.key === Qt.Key_K || event.key === Qt.Key_Up)
                            moveCurrentIndexUp();
                        else
                            return;
                        event.accepted = true;
                    }

                    delegate: Item {
                        id: cell

                        required property string modelData
                        required property int index
                        readonly property bool current: GridView.isCurrentItem
                        readonly property bool shown: modelData === root.background.wallId

                        width: grid.cellWidth
                        height: grid.cellHeight

                        // The cursor: a lichen ring with a soft halo outside it.
                        Rectangle {
                            anchors.fill: thumb
                            anchors.margins: -4
                            radius: 12
                            color: "transparent"
                            border.width: 4
                            border.color: Qt.alpha(M.Palette.lichen, 0.16)
                            visible: cell.current
                        }

                        ClippingRectangle {
                            id: thumb
                            x: 8
                            y: 8
                            width: parent.width - 16
                            height: parent.height - 16
                            radius: 8
                            color: M.Palette.bg
                            border.width: cell.current ? 2 : 1
                            border.color: cell.current ? M.Palette.lichen : M.Palette.line
                            opacity: cell.current || hover.hovered ? 1 : 0.62

                            Behavior on opacity {
                                NumberAnimation { duration: 140 }
                            }

                            Image {
                                anchors.fill: parent
                                anchors.margins: 1
                                source: "file://" + root.background.wallDir + "/" + root.background.walls[cell.modelData]
                                sourceSize: Qt.size(width * 1.5, height * 1.5)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                            }

                            // The one on screen now.
                            Rectangle {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                width: 7
                                height: 7
                                radius: 3.5
                                color: M.Palette.rose
                                visible: cell.shown
                            }

                            HoverHandler {
                                id: hover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                onTapped: win.choose(cell.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
