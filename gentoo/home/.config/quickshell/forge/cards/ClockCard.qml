// Large time, the date, and the month grid with today marked. The grid folds
// away with Session.calendarOpen (the bar's clock, or a click on the time);
// scroll over it, or use the arrows, to look at other months.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.widgets
import "../lib/fmt.js" as Fmt

Card {
    id: card

    label: "time"

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property date now: clock.date
    // Months away from the current one shown in the grid.
    property int shift: 0
    readonly property date shownMonth: new Date(now.getFullYear(), now.getMonth() + shift, 1)
    readonly property var cells: Fmt.monthGrid(shownMonth.getFullYear(), shownMonth.getMonth(), now)

    // Back to this month whenever the grid is folded.
    Connections {
        target: Session
        function onCalendarOpenChanged() {
            if (!Session.calendarOpen)
                card.shift = 0;
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 12

        MouseArea {
            Layout.fillWidth: true
            implicitHeight: timeRow.implicitHeight
            cursorShape: Qt.PointingHandCursor
            onClicked: Session.calendarOpen = !Session.calendarOpen

            RowLayout {
                id: timeRow
                width: parent.width
                spacing: 12
                Txt {
                    text: Qt.formatDateTime(card.now, "HH:mm")
                    font.pixelSize: 40
                    font.weight: Font.Medium
                    Layout.alignment: Qt.AlignBottom
                }
                ColumnLayout {
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 6
                    spacing: 1
                    Txt {
                        text: Qt.formatDateTime(card.now, "dddd").toLowerCase()
                    }
                    Txt {
                        text: Qt.formatDateTime(card.now, "d MMMM yyyy").toLowerCase()
                        muted: true
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        ColumnLayout {
            id: grid
            Layout.fillWidth: true
            spacing: 6
            visible: Session.calendarOpen

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.outline
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                Txt {
                    text: Qt.formatDateTime(card.shownMonth, "MMMM yyyy").toLowerCase()
                    small: true
                    Layout.fillWidth: true
                    MouseArea {
                        anchors.fill: parent
                        enabled: card.shift !== 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: card.shift = 0
                    }
                }
                IconButton {
                    glyph: "\u{F0141}"
                    size: 13
                    muted: true
                    onClicked: card.shift--
                }
                IconButton {
                    glyph: "\u{F0142}"
                    size: 13
                    muted: true
                    onClicked: card.shift++
                }
            }

            Grid {
                id: days
                Layout.fillWidth: true
                columns: 7
                readonly property real cell: width / 7

                Repeater {
                    model: ["mo", "tu", "we", "th", "fr", "sa", "su"]
                    Txt {
                        required property string modelData
                        width: days.cell
                        height: 22
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        small: true
                        color: Theme.outline
                    }
                }

                Repeater {
                    model: card.cells
                    Item {
                        required property var modelData
                        width: days.cell
                        height: 26

                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 22
                            radius: 6
                            color: Theme.text
                            visible: modelData.today
                        }
                        Txt {
                            anchors.centerIn: parent
                            text: modelData.day
                            color: modelData.today ? Theme.container
                                : modelData.inMonth ? Theme.text : Theme.outline
                            font.weight: modelData.today ? Font.DemiBold : Font.Normal
                        }
                    }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => card.shift += event.angleDelta.y > 0 ? -1 : 1
                }
            }
        }
    }
}
