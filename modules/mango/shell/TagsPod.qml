// The left island: a dot per tag that's showing or holds windows, then the
// layout glyph. The current tag is a 16 px lichen pill, tags with windows are
// rose dots, an urgent tag is a rose ring. A click shows that tag; a click on
// the glyph cycles tile -> dwindle -> grid. Hidden under a fullscreen window.
//
// This pod reserves the top strip for the windows. A layer anchored to a
// corner has no edge to reserve on (Quickshell can't name one), so it's
// anchored across the top and the right margin shrinks it back to the pod's
// width. Mango adds the top margin to the zone, so podHeight here keeps
// podHeight + gap clear, and the windows' own outer gap does the rest.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "." as M

PanelWindow {
    id: root

    readonly property var tags: M.Mango.tags
    // Fixed cells, so the width (and the margin that follows it) only steps
    // when a dot comes or goes, never while a pill slides.
    readonly property int cell: 22
    readonly property int pad: 10
    readonly property int podWidth: pad + tags.length * cell + divider.width + 2 * divider.anchors.leftMargin + glyph.width + pad

    visible: !M.Mango.fullscreen
    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: M.Palette.gap
        left: M.Palette.gap
        right: Math.max(0, (root.screen?.width ?? 0) - M.Palette.gap - root.podWidth)
    }
    implicitHeight: M.Palette.podHeight
    exclusiveZone: M.Palette.podHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "mango-pod"
    color: "transparent"

    M.Pod {
        anchors.fill: parent

        Row {
            id: dots
            x: root.pad
            height: parent.height

            Repeater {
                model: root.tags

                Item {
                    id: tag
                    required property var modelData
                    readonly property bool active: modelData.active
                    readonly property bool urgent: modelData.urgent && !active

                    width: root.cell
                    height: dots.height

                    // The dot itself: a pill when current, a ring when urgent.
                    Rectangle {
                        anchors.centerIn: parent
                        width: tag.active ? 16 : (hover.hovered ? 9 : 7)
                        height: tag.active ? 8 : width
                        radius: height / 2
                        color: tag.active ? M.Palette.lichen : tag.urgent ? "transparent" : M.Palette.rose
                        border.width: tag.urgent ? 1.5 : 0
                        border.color: M.Palette.rose
                        opacity: tag.active || tag.urgent || hover.hovered ? 1 : 0.8

                        Behavior on width {
                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 160 }
                        }
                    }

                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: M.Mango.focusTag(tag.modelData.index)
                    }
                }
            }
        }

        // A hairline between the tags and the layout.
        Rectangle {
            id: divider
            anchors.left: dots.right
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 12
            color: M.Palette.line
        }

        // The layout glyph (▥ tile, ◩ dwindle, ▦ grid), with a faint patch
        // on hover; a click cycles it.
        Rectangle {
            id: glyph
            anchors.left: divider.right
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 22
            radius: 8
            color: layoutHover.hovered ? Qt.alpha(M.Palette.text, 0.08) : "transparent"

            Behavior on color {
                ColorAnimation { duration: 160 }
            }

            Text {
                anchors.centerIn: parent
                text: M.Mango.layoutGlyph
                color: M.Palette.lichen
                font.family: M.Palette.font
                font.pixelSize: M.Palette.fontSize + 3
            }

            HoverHandler {
                id: layoutHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: M.Mango.cycleLayout()
            }
        }
    }
}
